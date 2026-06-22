#ifndef WISEEA_LOTSIZER_MQH
#define WISEEA_LOTSIZER_MQH

#include "../Core/Types.mqh"
#include "../Core/Config.mqh"
#include "../Core/Logger.mqh"
#include "../Core/Utils.mqh"

class CLotSizer
{
private:
   double ScoreMultiplier(const double final_score)
   {
      if(final_score >= 85.0) return 1.00;
      if(final_score >= 75.0) return 0.85;
      if(final_score >= 65.0) return 0.65;
      if(final_score >= 50.0) return 0.45;
      return 0.25;
   }

   double HealthMultiplier(const ENUM_STRATEGY_STATUS status)
   {
      switch(status)
      {
         case STRATEGY_ACTIVE:      return 1.00;
         case STRATEGY_REDUCED:     return 0.60;
         case STRATEGY_PAUSED:      return 0.20;
         case STRATEGY_QUARANTINED: return 0.00;
      }
      return 0.0;
   }

   double DrawdownMultiplier(const double dd_pct, const double max_dd_pct)
   {
      if(max_dd_pct <= 0.0) return 1.0;
      double ratio = dd_pct / max_dd_pct;
      if(ratio >= 1.0) return 0.0;
      if(ratio >= 0.75) return 0.25;
      if(ratio >= 0.50) return 0.50;
      if(ratio >= 0.25) return 0.75;
      return 1.0;
   }

   double ExecutionMultiplier(const double spread_points, const double max_spread_points)
   {
      if(max_spread_points <= 0.0) return 1.0;
      double ratio = spread_points / max_spread_points;
      if(ratio >= 1.0)  return 0.30;
      if(ratio >= 0.75) return 0.50;
      if(ratio >= 0.50) return 0.70;
      if(ratio >= 0.25) return 0.85;
      return 1.0;
   }

   double NormalizeLot(const string symbol, double lot)
   {
      double step = SymbolInfoDouble(symbol, SYMBOL_VOLUME_STEP);
      double vmin = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN);
      double vmax = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MAX);
      if(step <= 0.0) step = 0.01;
      lot = MathFloor(lot / step + 0.5) * step;
      if(lot < vmin) lot = vmin;
      if(lot > vmax) lot = vmax;
      return lot;
   }

public:
   double Size(const TradeCandidate &c, const ScoreBreakdown &score,
               const StrategyHealthStats &health, const ENUM_EXEC_MODE mode,
               const SConfig &cfg, const double dd_pct,
               const double spread_points)
   {
      if(mode == MODE_PAUSED) return 0.0;
      if(c.entry <= 0.0 || c.sl <= 0.0) return 0.0;

      double balance = AccountInfoDouble(ACCOUNT_BALANCE);
      if(balance <= 0.0) return 0.0;

      double risk_money = balance * cfg.risk_percent / 100.0;
      if(risk_money <= 0.0) return 0.0;

      double point = SymbolInfoDouble(c.symbol, SYMBOL_POINT);
      if(point <= 0.0) return 0.0;

      double sl_dist = c.entry - c.sl;
      if(sl_dist < 0.0) sl_dist = -sl_dist;
      double sl_points = sl_dist / point;
      if(sl_points <= 0.0) return 0.0;

      double money_per_lot = TickValueAdjusted(c.symbol, sl_points);
      if(money_per_lot <= 0.0) return 0.0;

      double lot = risk_money / money_per_lot;
      if(lot <= 0.0) return 0.0;

      lot *= ScoreMultiplier(score.finalScore);
      lot *= HealthMultiplier(health.status);
      lot *= DrawdownMultiplier(dd_pct, cfg.max_account_drawdown_pct);
      lot *= ExecutionMultiplier(spread_points, cfg.max_spread_points);

      if(mode == MODE_SAFE)    lot *= 0.50;
      if(mode == MODE_REDUCED) lot *= 0.70;

      lot = NormalizeLot(c.symbol, lot);
      if(lot <= 0.0) return 0.0;

      double vmax = SymbolInfoDouble(c.symbol, SYMBOL_VOLUME_MAX);
      double vmin = SymbolInfoDouble(c.symbol, SYMBOL_VOLUME_MIN);
      if(vmax > 0.0 && lot > vmax) lot = vmax;
      if(vmin > 0.0 && lot < vmin) lot = 0.0;
      return lot;
   }
};

#endif