#ifndef WISEEA_METRICSSTORE_MQH
#define WISEEA_METRICSSTORE_MQH

#include "../Core/Types.mqh"
#include "../Core/Utils.mqh"
#include "CsvLogger.mqh"

class CMetricsStore
{
private:
   CCsvStore  m_csv;
   string     m_signals_path;
   string     m_trades_path;
   string     m_equity_path;
   string     m_stats_path;

public:
   CMetricsStore()
   {
      m_signals_path = "WiseEA\\signals.csv";
      m_trades_path  = "WiseEA\\trades.csv";
      m_equity_path  = "WiseEA\\equity.csv";
      m_stats_path   = "WiseEA\\strategy_stats.csv";
   }

   void LogSignal(const TradeCandidate &c, const ScoreBreakdown &s, const ENUM_EXEC_MODE mode, const string outcome)
   {
      EnsureHeader(m_signals_path,
         "timestamp,strategy_id,symbol,direction,entry,sl,tp,rr,score_final,score_signal,score_regime,score_health,score_exec,score_risk,mode,outcome");
      string fields[16];
      fields[0]  = TimeStr(c.time);
      fields[1]  = c.strategy_id;
      fields[2]  = c.symbol;
      fields[3]  = IntegerToString(c.direction);
      fields[4]  = DoubleStr(c.entry, 5);
      fields[5]  = DoubleStr(c.sl, 5);
      fields[6]  = DoubleStr(c.tp, 5);
      fields[7]  = DoubleStr(c.rr, 4);
      fields[8]  = DoubleStr(s.finalScore, 4);
      fields[9]  = DoubleStr(s.signal, 4);
      fields[10] = DoubleStr(s.regime_fit, 4);
      fields[11] = DoubleStr(s.strategy_health, 4);
      fields[12] = DoubleStr(s.execution, 4);
      fields[13] = DoubleStr(s.risk_state, 4);
      fields[14] = ModeStr(mode);
      fields[15] = outcome;
      m_csv.Append(m_signals_path, fields);
   }

   void LogTrade(const string strategy_id, const string symbol, int direction,
                 double entry, double exit, double lot, double pnl, double r_multiple,
                 datetime open_time, datetime close_time)
   {
      EnsureHeader(m_trades_path,
         "timestamp,strategy_id,symbol,direction,entry,exit,lot,pnl,r_multiple,open_time,close_time");
      string fields[11];
      fields[0]  = TimeStr(close_time);
      fields[1]  = strategy_id;
      fields[2]  = symbol;
      fields[3]  = IntegerToString(direction);
      fields[4]  = DoubleStr(entry, 5);
      fields[5]  = DoubleStr(exit, 5);
      fields[6]  = DoubleStr(lot, 2);
      fields[7]  = DoubleStr(pnl, 2);
      fields[8]  = DoubleStr(r_multiple, 4);
      fields[9]  = TimeStr(open_time);
      fields[10] = TimeStr(close_time);
      m_csv.Append(m_trades_path, fields);
   }

   void LogEquity(datetime t, double balance, double equity, double floating_pl)
   {
      EnsureHeader(m_equity_path, "timestamp,balance,equity,floating_pl");
      string fields[4];
      fields[0] = TimeStr(t);
      fields[1] = DoubleStr(balance, 2);
      fields[2] = DoubleStr(equity, 2);
      fields[3] = DoubleStr(floating_pl, 2);
      m_csv.Append(m_equity_path, fields);
   }

   void LogStrategyStats(const string strategy_id, const StrategyHealthStats &h)
   {
      EnsureHeader(m_stats_path,
         "timestamp,strategy_id,trades_20,winrate_20,expectancy_20,profit_factor_20,drawdown_20,average_r_20,loss_streak,last_trade_time,status");
      string fields[11];
      fields[0]  = TimeStr(TimeCurrent());
      fields[1]  = strategy_id;
      fields[2]  = IntegerToString(h.trades_20);
      fields[3]  = DoubleStr(h.winrate_20, 4);
      fields[4]  = DoubleStr(h.expectancy_20, 4);
      fields[5]  = DoubleStr(h.profit_factor_20, 4);
      fields[6]  = DoubleStr(h.drawdown_20, 4);
      fields[7]  = DoubleStr(h.average_r_20, 4);
      fields[8]  = IntegerToString(h.loss_streak);
      fields[9]  = TimeStr(h.last_trade_time);
      fields[10] = StatusStr(h.status);
      m_csv.Append(m_stats_path, fields);
   }

   int LoadTradesForStrategy(const string strategy_id, int last_n, string &rows[])
   {
      ArrayResize(rows, 0);
      string all[];
      int total = m_csv.ReadAll(m_trades_path, all);
      if(total <= 0)
         return 0;
      string matched[];
      int mcount = 0;
      for(int i = 0; i < total; i++)
      {
         if(i == 0 && IsHeader(all[i]))
            continue;
         string parts[];
         int n = CsvSplit(all[i], parts);
         if(n < 2)
            continue;
         if(parts[1] == strategy_id)
         {
            ArrayResize(matched, mcount + 1);
            matched[mcount] = all[i];
            mcount++;
         }
      }
      int take = mcount;
      if(last_n > 0 && take > last_n)
         take = last_n;
      int start = mcount - take;
      ArrayResize(rows, take);
      for(int j = 0; j < take; j++)
         rows[j] = matched[start + j];
      return take;
   }

private:
   void EnsureHeader(const string filepath, const string header_line)
   {
      bool needs = false;
      if(!FileIsExist(filepath))
         needs = true;
      else if(FileSize(filepath) <= 0)
         needs = true;
      if(!needs)
         return;
      int h = FileOpen(filepath, FILE_WRITE|FILE_CSV|FILE_ANSI, ',');
      if(h == INVALID_HANDLE)
         return;
      FileWriteString(h, header_line + "\n");
      FileClose(h);
   }

   static bool IsHeader(const string line)
   {
      return StringFind(line, "strategy_id") >= 0 && StringFind(line, "timestamp") >= 0;
   }

   static string ModeStr(const ENUM_EXEC_MODE mode)
   {
      switch(mode)
      {
         case MODE_LIVE:    return "LIVE";
         case MODE_REDUCED: return "REDUCED";
         case MODE_SAFE:    return "SAFE";
         case MODE_PAUSED:  return "PAUSED";
      }
      return "UNKNOWN";
   }

   static string StatusStr(const ENUM_STRATEGY_STATUS st)
   {
      switch(st)
      {
         case STRATEGY_ACTIVE:      return "ACTIVE";
         case STRATEGY_REDUCED:     return "REDUCED";
         case STRATEGY_PAUSED:      return "PAUSED";
         case STRATEGY_QUARANTINED: return "QUARANTINED";
      }
      return "UNKNOWN";
   }
};

#endif