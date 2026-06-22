#ifndef WISEEA_TRADESCORER_MQH
#define WISEEA_TRADESCORER_MQH

#include "../Core/Types.mqh"
#include "../Core/Config.mqh"
#include "../Core/ScoreMath.mqh"
#include "../Core/Utils.mqh"
#include "RegimeFitScorer.mqh"
#include "StrategyHealthScorer.mqh"

class CTradeScorer
{
private:
   CRegimeFitScorer       m_regime;
   CStrategyHealthScorer  m_health;

public:
   ScoreBreakdown Score(const TradeCandidate &c, const ENUM_MARKET_STATE state,
                        const StrategyHealthStats &health, const SConfig &cfg,
                        const double spread_points, const double slippage_points)
   {
      ScoreBreakdown s;
      ZeroMemory(s);

      s.signal           = SignalScore(c);
      s.regime_fit       = m_regime.Fit(c.strategy_id, state, cfg);
      s.strategy_health  = StrategyHealthScore(health);
      s.execution        = ExecutionScore(spread_points, slippage_points, cfg);
      s.risk_state       = RiskStateScore(cfg);
      s.finalScore            = CombineScores(s, cfg);
      return s;
   }

   string Explain(const ScoreBreakdown &s)
   {
      return "sig=" + DoubleToString(s.signal, 1)
           + " reg=" + DoubleToString(s.regime_fit, 1)
           + " hp="  + DoubleToString(s.strategy_health, 1)
           + " exe=" + DoubleToString(s.execution, 1)
           + " rsk=" + DoubleToString(s.risk_state, 1)
           + " final=" + DoubleToString(s.finalScore, 1);
   }

   double AccountRiskState(const SConfig &cfg)
   {
      double balance = AccountInfoDouble(ACCOUNT_BALANCE);
      double equity  = AccountInfoDouble(ACCOUNT_EQUITY);
      double freeM   = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
      if(balance <= 0.0) return 50.0;

      double ddPct = 0.0;
      if(equity < balance) ddPct = 100.0 * (balance - equity) / balance;
      double ddScore = 100.0 * (1.0 - ddPct / cfg.max_account_drawdown_pct);
      if(ddScore < 0.0) ddScore = 0.0;

      double fmRatio = (equity > 0.0) ? (freeM / equity) : 0.0;
      double fmThreshold = cfg.min_free_margin_pct / 100.0;
      double fmScale = 1.0;
      if(fmThreshold > 0.0 && fmRatio < fmThreshold)
         fmScale = (fmThreshold > 0.0) ? (fmRatio / fmThreshold) : 0.0;
      if(fmScale < 0.0) fmScale = 0.0;
      if(fmScale > 1.0) fmScale = 1.0;

      double score = ddScore * fmScale;
      if(score < 0.0) score = 0.0;
      if(score > 100.0) score = 100.0;
      return score;
   }

private:
   double SignalScore(const TradeCandidate &c)
   {
      return Clamp(c.raw_score, 0.0, 100.0);
   }

   double StrategyHealthScore(const StrategyHealthStats &h)
   {
      if(h.trades_20 <= 0)
         return 50.0;

      double winComp = h.winrate_20;
      double expComp = Clamp(50.0 + 50.0 * h.expectancy_20, 0.0, 100.0);
      double pfComp  = (h.profit_factor_20 >= 99.0) ? 100.0
                                                   : Clamp(100.0 * h.profit_factor_20 / 3.0, 0.0, 100.0);
      double ddComp  = Clamp(100.0 - 10.0 * h.drawdown_20, 0.0, 100.0);

      double score = 0.30 * winComp + 0.30 * expComp + 0.20 * pfComp + 0.20 * ddComp;
      return Clamp(score, 0.0, 100.0);
   }

   double ExecutionScore(const double spread_points, const double slippage_points, const SConfig &cfg)
   {
      double maxRef = cfg.max_spread_points;
      if(maxRef <= 0.0) maxRef = 30.0;
      double ratio = (spread_points + slippage_points) / maxRef;
      double score = 100.0 - 50.0 * ratio;
      return Clamp(score, 0.0, 100.0);
   }

   double RiskStateScore(const SConfig &cfg)
   {
      return AccountRiskState(cfg);
   }
};

#endif