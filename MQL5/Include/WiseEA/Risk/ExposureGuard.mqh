#ifndef WISEEA_EXPOSUREGUARD_MQH
#define WISEEA_EXPOSUREGUARD_MQH

#include "../Core/Types.mqh"
#include "../Core/Config.mqh"
#include "../Core/Logger.mqh"
#include "../Core/Utils.mqh"

class CExposureGuard
{
private:
   int      m_open_total;
   int      m_per_symbol_total;
   int      m_per_strategy_total;
   double   m_total_lot;
   string   m_symbols[];
   int      m_symbol_counts[];
   string   m_strategies[];
   int      m_strategy_counts[];

   int FindIdx(string &arr[], const string key)
   {
      int n = ArraySize(arr);
      for(int i = 0; i < n; i++)
         if(arr[i] == key) return i;
      return -1;
   }

   void IncSymbol(const string sym)
   {
      int idx = FindIdx(m_symbols, sym);
      if(idx < 0)
      {
         int n = ArraySize(m_symbols);
         ArrayResize(m_symbols, n + 1);
         ArrayResize(m_symbol_counts, n + 1);
         m_symbols[n] = sym;
         m_symbol_counts[n] = 1;
      }
      else
         m_symbol_counts[idx]++;
   }

   void IncStrategy(const string strat)
   {
      int idx = FindIdx(m_strategies, strat);
      if(idx < 0)
      {
         int n = ArraySize(m_strategies);
         ArrayResize(m_strategies, n + 1);
         ArrayResize(m_strategy_counts, n + 1);
         m_strategies[n] = strat;
         m_strategy_counts[n] = 1;
      }
      else
         m_strategy_counts[idx]++;
   }

public:
   CExposureGuard()
   {
      m_open_total = 0;
      m_per_symbol_total = 0;
      m_per_strategy_total = 0;
      m_total_lot = 0.0;
      ArrayResize(m_symbols, 0);
      ArrayResize(m_symbol_counts, 0);
      ArrayResize(m_strategies, 0);
      ArrayResize(m_strategy_counts, 0);
   }

   void Refresh()
   {
      m_open_total = 0;
      m_total_lot  = 0.0;
      ArrayResize(m_symbols, 0);
      ArrayResize(m_symbol_counts, 0);
      ArrayResize(m_strategies, 0);
      ArrayResize(m_strategy_counts, 0);

      int total = PositionsTotal();
      for(int i = 0; i < total; i++)
      {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0) continue;
         if(!PositionSelectByTicket(ticket)) continue;

         m_open_total++;
         double vol = PositionGetDouble(POSITION_VOLUME);
         m_total_lot += vol;

         string sym = PositionGetString(POSITION_SYMBOL);
         IncSymbol(sym);

         string strat = "";
         if(PositionGetString(POSITION_COMMENT) != "")
         {
            string cmt = PositionGetString(POSITION_COMMENT);
            string parts[];
            int n = CsvSplit(cmt, parts);
            if(n > 0) strat = parts[0];
         }
         if(strat == "") strat = "unknown";
         IncStrategy(strat);
      }
      m_per_symbol_total   = (ArraySize(m_symbol_counts)   > 0) ? m_symbol_counts[0]   : 0;
      m_per_strategy_total = (ArraySize(m_strategy_counts) > 0) ? m_strategy_counts[0] : 0;
   }

   int    OpenTotal()                   { return m_open_total; }
   double TotalLot()                    { return m_total_lot; }
   int    OpenForSymbol(const string s) { int i = FindIdx(m_symbols, s);   return (i < 0) ? 0 : m_symbol_counts[i]; }
   int    OpenForStrategy(const string s){ int i = FindIdx(m_strategies, s); return (i < 0) ? 0 : m_strategy_counts[i]; }

   bool WithinLimits(const SConfig &cfg, string &reason)
   {
      if(m_open_total > cfg.max_open_trades)
      {
         reason = "max_open_trades:" + IntegerToString(m_open_total) + ">" + IntegerToString(cfg.max_open_trades);
         return false;
      }
      if(m_total_lot > cfg.max_total_lot)
      {
         reason = "max_total_lot:" + DoubleToString(m_total_lot, 2) + ">" + DoubleToString(cfg.max_total_lot, 2);
         return false;
      }
      int ns = ArraySize(m_symbols);
      for(int i = 0; i < ns; i++)
      {
         if(m_symbol_counts[i] > cfg.max_trades_per_symbol)
         {
            reason = "max_trades_per_symbol:" + m_symbols[i] + ":" + IntegerToString(m_symbol_counts[i]);
            return false;
         }
      }
      int nst = ArraySize(m_strategies);
      for(int i = 0; i < nst; i++)
      {
         if(m_strategy_counts[i] > cfg.max_trades_per_strategy)
         {
            reason = "max_trades_per_strategy:" + m_strategies[i] + ":" + IntegerToString(m_strategy_counts[i]);
            return false;
         }
      }
      reason = "ok";
      return true;
   }
};

#endif