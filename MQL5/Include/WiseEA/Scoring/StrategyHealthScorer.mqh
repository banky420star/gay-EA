#ifndef WISEEA_STRATEGYHEALTHSCORER_MQH
#define WISEEA_STRATEGYHEALTHSCORER_MQH

#include "../Core/Types.mqh"
#include "../Core/Config.mqh"
#include "../Core/Utils.mqh"

struct TradeRecord
{
   string   strategy_id;
   string   symbol;
   datetime close_time;
   double   r_multiple;
   double   profit;
};

class CStrategyHealthScorer
{
public:
   StrategyHealthStats Compute(const string strategy_id, const SConfig &cfg)
   {
      TradeRecord recs[];
      int n = LoadRecentTrades(strategy_id, 20, recs);
      return ComputeFromTrades(strategy_id, cfg, recs, n);
   }

   StrategyHealthStats ComputeFromTrades(const string strategy_id, const SConfig &cfg,
                                         const TradeRecord &recs[], const int count)
   {
      StrategyHealthStats h;
      ZeroMemory(h);
      h.status = STRATEGY_ACTIVE;

      if(count <= 0)
      {
         h.trades_20 = 0;
         h.winrate_20 = 50.0;
         h.expectancy_20 = 0.0;
         h.profit_factor_20 = 0.0;
         h.drawdown_20 = 0.0;
         h.average_r_20 = 0.0;
         h.loss_streak = 0;
         h.last_trade_time = 0;
         h.status = DeriveStatus(h, cfg);
         return h;
      }

      int n = count;
      double sumR = 0.0;
      double grossProfit = 0.0;
      double grossLoss = 0.0;
      int wins = 0;
      double cumR = 0.0;
      double peak = 0.0;
      double maxDD = 0.0;
      int lossStreak = 0;
      int curStreak = 0;
      datetime lastTime = 0;

      for(int i = 0; i < n; i++)
      {
         double r = recs[i].r_multiple;
         sumR += r;
         if(r > 0.0) { grossProfit += r; wins++; curStreak = 0; }
         else        { grossLoss  += -r; curStreak++; if(curStreak > lossStreak) lossStreak = curStreak; }

         cumR += r;
         if(cumR > peak) peak = cumR;
         double dd = peak - cumR;
         if(dd > maxDD) maxDD = dd;

         if(recs[i].close_time > lastTime) lastTime = recs[i].close_time;
      }

      h.trades_20           = n;
      h.winrate_20          = 100.0 * (double)wins / (double)n;
      h.expectancy_20       = sumR / (double)n;
      h.average_r_20        = sumR / (double)n;
      h.profit_factor_20    = (grossLoss > 0.0) ? (grossProfit / grossLoss)
                                                : (grossProfit > 0.0 ? 99.0 : 0.0);
      h.drawdown_20         = maxDD;
      h.loss_streak         = lossStreak;
      h.last_trade_time     = lastTime;
      h.status              = DeriveStatus(h, cfg);
      return h;
   }

   ENUM_STRATEGY_STATUS DeriveStatus(const StrategyHealthStats &h, const SConfig &cfg)
   {
      if(h.trades_20 < 3)
         return STRATEGY_ACTIVE;

      double ddPct = h.drawdown_20;
      double lowDD = cfg.max_account_drawdown_pct * 0.3;
      double highDD = cfg.max_account_drawdown_pct * 0.6;

      if(h.expectancy_20 < -1.0 || h.loss_streak >= 5)
         return STRATEGY_QUARANTINED;

      if(h.expectancy_20 < 0.0 && h.loss_streak >= 3)
         return STRATEGY_PAUSED;

      if(MathAbs(h.expectancy_20) <= 0.15 || ddPct >= highDD)
         return STRATEGY_REDUCED;

      if(h.expectancy_20 > 0.0 && ddPct < lowDD)
         return STRATEGY_ACTIVE;

      if(h.expectancy_20 > 0.0)
         return STRATEGY_REDUCED;

      return STRATEGY_PAUSED;
   }

   double HealthMultiplier(const ENUM_STRATEGY_STATUS status)
   {
      switch(status)
      {
         case STRATEGY_ACTIVE:      return 1.0;
         case STRATEGY_REDUCED:     return 0.5;
         case STRATEGY_PAUSED:      return 0.25;
         case STRATEGY_QUARANTINED: return 0.0;
      }
      return 0.0;
   }

   int LoadRecentTrades(const string strategy_id, const int max_n, TradeRecord &out[])
   {
      ArrayResize(out, 0);
      int h = FileOpen("WiseEA\\trades.csv", FILE_READ|FILE_CSV|FILE_ANSI, ',');
      if(h == INVALID_HANDLE)
         return 0;

      TradeRecord tmp[];
      int total = 0;
      while(!FileIsEnding(h))
      {
         string line = FileReadString(h);
         if(StringLen(line) == 0) continue;
         if(StringFind(line, "strategy_id") == 0) continue;
         string parts[];
         int ncol = CsvSplit(line, parts);
         if(ncol < 4) continue;
         if(parts[0] != strategy_id) continue;
         ArrayResize(tmp, total + 1);
         tmp[total].strategy_id = parts[0];
         tmp[total].symbol      = (ncol > 1) ? parts[1] : "";
         tmp[total].close_time  = (datetime)StringToTime((ncol > 2) ? parts[2] : "0");
         tmp[total].r_multiple  = StringToDouble((ncol > 3) ? parts[3] : "0");
         tmp[total].profit      = StringToDouble((ncol > 4) ? parts[4] : "0");
         total++;
      }
      FileClose(h);

      int start = (total > max_n) ? (total - max_n) : 0;
      int take = total - start;
      ArrayResize(out, take);
      for(int i = 0; i < take; i++)
         out[i] = tmp[start + i];
      return take;
   }
};

#endif