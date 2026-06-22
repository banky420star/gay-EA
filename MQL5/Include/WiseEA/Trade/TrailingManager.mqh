#ifndef WISEEA_TRAILINGMANAGER_MQH
#define WISEEA_TRAILINGMANAGER_MQH

#ifndef WISEEA_MAGIC_DEFINED
#define WISEEA_MAGIC_DEFINED
#define WISEEA_MAGIC 990100
#endif

#include <Trade\Trade.mqh>
#include "../Core/Types.mqh"
#include "../Core/Config.mqh"
#include "../Core/Logger.mqh"
#include "../Core/Utils.mqh"

enum ENUM_TRAIL_MODE
{
   TRAIL_OFF,
   TRAIL_ATR,
   TRAIL_SWING,
   TRAIL_BE
};

class CTrailingManager
{
private:
   CTrade          m_trade;
   ENUM_TRAIL_MODE m_mode;
   double          m_atr_mult;
   int             m_atr_period;
   int             m_swing_lookback;
   double          m_be_r_multiple;

public:
   CTrailingManager()
   {
      m_trade.SetExpertMagicNumber(WISEEA_MAGIC);
      m_mode           = TRAIL_ATR;
      m_atr_mult       = 2.0;
      m_atr_period     = 14;
      m_swing_lookback = 20;
      m_be_r_multiple  = 1.0;
   }

   void SetMode(ENUM_TRAIL_MODE mode)        { m_mode = mode; }
   void SetAtrMult(double mult)              { m_atr_mult = mult; }
   void SetAtrPeriod(int period)             { m_atr_period = period; }
   void SetSwingLookback(int bars)           { m_swing_lookback = bars; }
   void SetBeRMultiple(double r)             { m_be_r_multiple = r; }

   void Manage(const SConfig &cfg)
   {
      if(m_mode == TRAIL_OFF) return;

      int total = PositionsTotal();
      for(int i = 0; i < total; i++)
      {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0) continue;
         if(!PositionSelectByTicket(ticket)) continue;
         if((long)PositionGetInteger(POSITION_MAGIC) != WISEEA_MAGIC) continue;

         long type = PositionGetInteger(POSITION_TYPE);
         int dir = (type == POSITION_TYPE_BUY) ? 1 : -1;
         string sym = PositionGetString(POSITION_SYMBOL);
         double entry = PositionGetDouble(POSITION_PRICE_OPEN);
         double sl    = PositionGetDouble(POSITION_SL);
         double cur   = PositionGetDouble(POSITION_PRICE_CURRENT);

         if(sl <= 0.0) continue;
         double risk = MathAbs(entry - sl);
         if(risk <= 0.0) continue;

         double progress = (dir > 0) ? (cur - entry) / risk : (entry - cur) / risk;

         double newSL = 0.0;
         bool apply = false;

         if(m_mode == TRAIL_BE)
         {
            if(progress >= m_be_r_multiple)
            {
               newSL = entry;
               apply = true;
            }
         }
         else if(m_mode == TRAIL_ATR)
         {
            double atr = AtrValue(sym, m_atr_period);
            if(atr > 0.0)
            {
               newSL = (dir > 0) ? cur - atr * m_atr_mult : cur + atr * m_atr_mult;
               apply = true;
            }
         }
         else if(m_mode == TRAIL_SWING)
         {
            double swing = StructureStop(sym, dir, m_swing_lookback);
            if(swing > 0.0)
            {
               newSL = swing;
               apply = true;
            }
         }

         if(!apply) continue;

         if(!RespectStopsLevel(sym, dir, cur, newSL)) continue;

         if(dir > 0 && newSL <= sl + _Point) continue;
         if(dir < 0 && newSL >= sl - _Point) continue;

         if(m_trade.PositionModify(ticket, newSL, PositionGetDouble(POSITION_TP)))
         {
            CLogger::Instance().Info("TRAIL ticket=" + IntegerToString((long)ticket)
               + " mode=" + ModeStr(m_mode)
               + " oldSL=" + DoubleStr(sl, _Digits)
               + " newSL=" + DoubleStr(newSL, _Digits)
               + " R=" + DoubleStr(progress, 2));
         }
         else
         {
            CLogger::Instance().Warn("TRAIL fail ticket=" + IntegerToString((long)ticket)
               + " rc=" + IntegerToString(m_trade.ResultRetcode()));
         }
      }
   }

private:
   double AtrValue(string symbol, int period)
   {
      int handle = iATR(symbol, PERIOD_CURRENT, period);
      if(handle == INVALID_HANDLE) return 0.0;
      double buf[];
      if(CopyBuffer(handle, 0, 0, 1, buf) < 1) { IndicatorRelease(handle); return 0.0; }
      IndicatorRelease(handle);
      return buf[0];
   }

   double StructureStop(string symbol, int direction, int lookback)
   {
      if(lookback < 3) lookback = 20;
      int bars = Bars(symbol, PERIOD_CURRENT);
      if(bars < lookback + 1) lookback = bars - 1;
      if(lookback < 2) return 0.0;
      if(direction > 0)
      {
         int idx = iLowest(symbol, PERIOD_CURRENT, MODE_LOW, lookback, 1);
         if(idx < 0) return 0.0;
         return iLow(symbol, PERIOD_CURRENT, idx);
      }
      else
      {
         int idx = iHighest(symbol, PERIOD_CURRENT, MODE_HIGH, lookback, 1);
         if(idx < 0) return 0.0;
         return iHigh(symbol, PERIOD_CURRENT, idx);
      }
   }

   bool RespectStopsLevel(string sym, int dir, double currentPrice, double &sl)
   {
      double point = SymbolInfoDouble(sym, SYMBOL_POINT);
      long stopsLevel = SymbolInfoInteger(sym, SYMBOL_TRADE_STOPS_LEVEL);
      double minDist = stopsLevel * point;
      if(minDist <= 0.0) return true;

      double dist = MathAbs(currentPrice - sl);
      if(dist < minDist)
      {
         if(dir > 0) sl = currentPrice - minDist;
         else        sl = currentPrice + minDist;
      }
      return true;
   }

   string ModeStr(ENUM_TRAIL_MODE m)
   {
      switch(m)
      {
         case TRAIL_OFF:   return "OFF";
         case TRAIL_ATR:   return "ATR";
         case TRAIL_SWING: return "SWING";
         case TRAIL_BE:    return "BE";
      }
      return "?";
   }
};

#endif