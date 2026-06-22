#ifndef WISEEA_PARTIALCLOSEMANAGER_MQH
#define WISEEA_PARTIALCLOSEMANAGER_MQH

#ifndef WISEEA_MAGIC_DEFINED
#define WISEEA_MAGIC_DEFINED
#define WISEEA_MAGIC 990100
#endif

#include <Trade\Trade.mqh>
#include "../Core/Types.mqh"
#include "../Core/Config.mqh"
#include "../Core/Logger.mqh"
#include "../Core/Utils.mqh"

struct SPartialState
{
   ulong   ticket;
   bool    stage1_done;
   bool    stage2_done;
};

class CPartialCloseManager
{
private:
   SPartialState m_states[];
   int           m_stateCount;
   string        m_statePath;
   CTrade        m_trade;

   double        m_tp1_r;
   double        m_tp2_r;
   double        m_tp1_frac;
   double        m_tp2_frac;

public:
   CPartialCloseManager()
   {
      m_stateCount = 0;
      m_statePath  = "WiseEA\\partial_state.csv";
      m_trade.SetExpertMagicNumber(WISEEA_MAGIC);
      m_tp1_r    = 1.0;
      m_tp2_r    = 2.0;
      m_tp1_frac = 0.30;
      m_tp2_frac = 0.40;
   }

   void SetFractions(double tp1Frac, double tp2Frac)
   {
      m_tp1_frac = tp1Frac;
      m_tp2_frac = tp2Frac;
   }

   void Init()
   {
      LoadState();
   }

   void Manage(const SConfig &cfg)
   {
      CleanStale();
      int total = PositionsTotal();
      for(int i = 0; i < total; i++)
      {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0) continue;
         if(!PositionSelectByTicket(ticket)) continue;
         if((long)PositionGetInteger(POSITION_MAGIC) != WISEEA_MAGIC) continue;

         long type = PositionGetInteger(POSITION_TYPE);
         int dir = (type == POSITION_TYPE_BUY) ? 1 : -1;
         double entry = PositionGetDouble(POSITION_PRICE_OPEN);
         double sl    = PositionGetDouble(POSITION_SL);
         double vol   = PositionGetDouble(POSITION_VOLUME);
         string sym   = PositionGetString(POSITION_SYMBOL);
         double cur   = PositionGetDouble(POSITION_PRICE_CURRENT);

         if(sl <= 0.0) continue;
         double risk = MathAbs(entry - sl);
         if(risk <= 0.0) continue;

         double progress = (dir > 0) ? (cur - entry) / risk : (entry - cur) / risk;

         int idx = FindState(ticket);
         if(idx < 0) idx = AddState(ticket, false, false);

         if(!m_states[idx].stage1_done && progress >= m_tp1_r)
         {
            double closeVol = NormalizeVolume(sym, vol * m_tp1_frac);
            if(closeVol > 0.0 && m_trade.PositionClosePartial(ticket, closeVol))
            {
               m_states[idx].stage1_done = true;
               CLogger::Instance().Info("TP1 ticket=" + IntegerToString((long)ticket)
                  + " closed=" + DoubleStr(closeVol, 2)
                  + " R=" + DoubleStr(progress, 2));
               SaveState();
            }
            else
            {
               CLogger::Instance().Warn("TP1 fail ticket=" + IntegerToString((long)ticket)
                  + " rc=" + IntegerToString(m_trade.ResultRetcode()));
            }
         }

         if(!m_states[idx].stage2_done && progress >= m_tp2_r)
         {
            double remaining = PositionVolume(ticket);
            if(remaining <= 0.0) { m_states[idx].stage2_done = true; SaveState(); continue; }
            double baseVol = vol * m_tp2_frac;
            double closeVol = NormalizeVolume(sym, MathMin(baseVol, remaining));
            if(closeVol > 0.0 && m_trade.PositionClosePartial(ticket, closeVol))
            {
               m_states[idx].stage2_done = true;
               CLogger::Instance().Info("TP2 ticket=" + IntegerToString((long)ticket)
                  + " closed=" + DoubleStr(closeVol, 2)
                  + " R=" + DoubleStr(progress, 2));
               SaveState();
            }
            else
            {
               CLogger::Instance().Warn("TP2 fail ticket=" + IntegerToString((long)ticket)
                  + " rc=" + IntegerToString(m_trade.ResultRetcode()));
            }
         }
      }
   }

private:
   double PositionVolume(ulong ticket)
   {
      if(!PositionSelectByTicket(ticket)) return 0.0;
      return PositionGetDouble(POSITION_VOLUME);
   }

   double NormalizeVolume(string sym, double vol)
   {
      double minLot = SymbolInfoDouble(sym, SYMBOL_VOLUME_MIN);
      double maxLot = SymbolInfoDouble(sym, SYMBOL_VOLUME_MAX);
      double step   = SymbolInfoDouble(sym, SYMBOL_VOLUME_STEP);
      if(vol < minLot) return 0.0;
      if(step > 0.0) vol = MathFloor(vol / step) * step;
      if(vol > maxLot) vol = maxLot;
      if(vol < minLot) return 0.0;
      return vol;
   }

   int FindState(ulong ticket)
   {
      for(int i = 0; i < m_stateCount; i++)
         if(m_states[i].ticket == ticket) return i;
      return -1;
   }

   int AddState(ulong ticket, bool s1, bool s2)
   {
      ArrayResize(m_states, m_stateCount + 1);
      m_states[m_stateCount].ticket       = ticket;
      m_states[m_stateCount].stage1_done  = s1;
      m_states[m_stateCount].stage2_done  = s2;
      m_stateCount++;
      return m_stateCount - 1;
   }

   void CleanStale()
   {
      SPartialState kept[];
      int keptCount = 0;
      for(int i = 0; i < m_stateCount; i++)
      {
         if(PositionSelectByTicket(m_states[i].ticket))
         {
            ArrayResize(kept, keptCount + 1);
            kept[keptCount] = m_states[i];
            keptCount++;
         }
      }
      ArrayResize(m_states, keptCount);
      for(int i = 0; i < keptCount; i++) m_states[i] = kept[i];
      m_stateCount = keptCount;
   }

   void LoadState()
   {
      m_stateCount = 0;
      ArrayResize(m_states, 0);
      int h = FileOpen(m_statePath, FILE_READ | FILE_CSV | FILE_ANSI, ',');
      if(h == INVALID_HANDLE) return;
      while(!FileIsEnding(h))
      {
         string t = FileReadString(h);
         if(FileIsEnding(h) || StringLen(t) == 0) break;
         string s1 = FileReadString(h);
         string s2 = FileReadString(h);
         ulong tk = (ulong)StringToInteger(t);
         bool b1 = (StringToInteger(s1) != 0);
         bool b2 = (StringToInteger(s2) != 0);
         if(tk != 0) AddState(tk, b1, b2);
      }
      FileClose(h);
      CLogger::Instance().Info("PartialClose state loaded entries=" + IntegerToString(m_stateCount));
   }

   void SaveState()
   {
      int h = FileOpen(m_statePath, FILE_WRITE | FILE_CSV | FILE_ANSI, ',');
      if(h == INVALID_HANDLE) { CLogger::Instance().Warn("PartialClose save failed"); return; }
      for(int i = 0; i < m_stateCount; i++)
      {
         FileWriteString(h, IntegerToString((long)m_states[i].ticket) + ",");
         FileWriteString(h, (m_states[i].stage1_done ? "1" : "0") + ",");
         FileWriteString(h, (m_states[i].stage2_done ? "1" : "0") + "\n");
      }
      FileClose(h);
   }
};

#endif