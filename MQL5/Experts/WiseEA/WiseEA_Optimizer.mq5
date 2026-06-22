#property strict
#property version   "1.00"
#property copyright "WiseEA"
#property link      ""

//+------------------------------------------------------------------+
//| WiseEA_Optimizer                                                 |
//| Role: parameter-optimization target for the MT5 genetic algo.    |
//| Exposes every sweep-relevant knob as an `input`, runs a minimal  |
//| pipeline (state detect -> score -> execute) with no dashboard /  |
//| event feed so each tester pass runs as fast as possible. Optimize|
//| on Custom max (profit factor / max drawdown / recovery factor).  |
//+------------------------------------------------------------------+

#include <WiseEA/Core/Types.mqh>
#include <WiseEA/Core/Utils.mqh>
#include <WiseEA/Core/Logger.mqh>
#include <WiseEA/Core/Config.mqh>
#include <WiseEA/Core/ScoreMath.mqh>

//--- risk / governor
input double InpRiskPercent             = 0.5;
input double InpMaxDailyLossPct         = 3.0;
input double InpMaxWeeklyLossPct        = 6.0;
input double InpMaxAccountDrawdownPct   = 15.0;
input int    InpMaxOpenTrades           = 5;
input int    InpMaxTradesPerSymbol      = 1;
input int    InpMaxTradesPerStrategy    = 2;
input double InpMaxTotalLot             = 2.0;
input double InpMaxSpreadPoints         = 30.0;
input double InpMinFreeMarginPct        = 30.0;

//--- score weights
input double InpSignalWeight            = 0.30;
input double InpRegimeWeight            = 0.25;
input double InpHealthWeight            = 0.20;
input double InpExecWeight              = 0.15;
input double InpRiskWeight              = 0.10;

//--- score thresholds
input double InpFullRiskThreshold       = 85.0;
input double InpNormalThreshold         = 75.0;
input double InpReducedThreshold        = 65.0;
input double InpWatchThreshold          = 50.0;

//--- indicator params
input int    InpAtrPeriod               = 14;
input double InpAdxThreshold            = 25.0;
input int    InpEmaFast                 = 20;
input int    InpEmaSlow                 = 50;
input int    InpRsiPeriod               = 14;

//--- trailing / partial-TP (wired when Trade module lands)
enum ENUM_TRAILING_MODE
{
   TRAIL_NONE     = 0,
   TRAIL_FIXED    = 1,
   TRAIL_ATR      = 2,
   TRAIL_PERCENT  = 3
};
input ENUM_TRAILING_MODE InpTrailingMode   = TRAIL_ATR;
input double InpTrailingFixedPoints         = 200.0;  // fixed trail distance in points
input double InpTrailingAtrMult             = 1.5;    // ATR multiplier for TRAIL_ATR
input double InpTrailingPercent             = 30.0;   // percent of profit to trail for TRAIL_PERCENT
input double InpPartialTp1Ratio             = 0.33;   // fraction closed at first TP
input double InpPartialTp2Ratio             = 0.33;   // fraction closed at second TP
input double InpPartialTp3Ratio             = 0.34;   // fraction held to final TP

#define OPT_MAX_CANDIDATES 8

SConfig            g_cfg;
ENUM_MARKET_STATE  g_state = STATE_DEAD_MARKET;

TradeCandidate     g_candidates[OPT_MAX_CANDIDATES];
ScoreBreakdown     g_scores[OPT_MAX_CANDIDATES];
int                g_candidateCount = 0;

int OnInit()
{
   g_cfg.Load();
   ApplyInputsToConfig(g_cfg);
   CLogger::Instance().SetSource("WiseEA_Optimizer");
   CLogger::Instance().SetLevel(LVL_WARN); // minimize log overhead during optimization
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
}

void OnTick()
{
   DetectMarketState();
   GenerateCandidates();
   ScoreCandidates();
   ExecuteBestCandidate();
}

void ApplyInputsToConfig(SConfig &c)
{
   c.risk_percent              = InpRiskPercent;
   c.max_daily_loss_pct        = InpMaxDailyLossPct;
   c.max_weekly_loss_pct       = InpMaxWeeklyLossPct;
   c.max_account_drawdown_pct  = InpMaxAccountDrawdownPct;
   c.max_open_trades           = InpMaxOpenTrades;
   c.max_trades_per_symbol     = InpMaxTradesPerSymbol;
   c.max_trades_per_strategy   = InpMaxTradesPerStrategy;
   c.max_total_lot             = InpMaxTotalLot;
   c.max_spread_points         = InpMaxSpreadPoints;
   c.min_free_margin_pct       = InpMinFreeMarginPct;
   c.signal_w                  = InpSignalWeight;
   c.regime_w                  = InpRegimeWeight;
   c.health_w                  = InpHealthWeight;
   c.exec_w                    = InpExecWeight;
   c.risk_w                    = InpRiskWeight;
   c.full_risk_threshold       = InpFullRiskThreshold;
   c.normal_threshold          = InpNormalThreshold;
   c.reduced_threshold         = InpReducedThreshold;
   c.watch_threshold           = InpWatchThreshold;
   c.atr_period                = InpAtrPeriod;
   c.adx_threshold             = InpAdxThreshold;
   c.ema_fast                  = InpEmaFast;
   c.ema_slow                  = InpEmaSlow;
   c.rsi_period                = InpRsiPeriod;
}

//+------------------------------------------------------------------+
//| Minimal pipeline - no dashboard, no event feed.                  |
//+------------------------------------------------------------------+
void DetectMarketState()
{
   // TODO integrate MarketStateDetector (InpAtrPeriod, InpAdxThreshold, InpEmaFast/Slow, InpRsiPeriod)
   g_state = STATE_TREND;
}

void GenerateCandidates()
{
   // TODO integrate StrategyEngine using InpTrailingMode + InpPartialTp* ratios via Trade module
   g_candidateCount = 0;
}

void ScoreCandidates()
{
   // TODO integrate ScoringEngine
   for(int i = 0; i < g_candidateCount; i++)
   {
      ScoreBreakdown sb;
      sb.signal          = 0.0;
      sb.regime_fit      = 0.0;
      sb.strategy_health = 0.0;
      sb.execution       = 0.0;
      sb.risk_state      = 0.0;
      sb.finalScore           = CombineScores(sb, g_cfg);
      g_scores[i]        = sb;
   }
}

void ExecuteBestCandidate()
{
   if(g_candidateCount <= 0) return;
   int bestIdx = 0;
   for(int i = 1; i < g_candidateCount; i++)
      if(g_scores[i].finalScore > g_scores[bestIdx].finalScore) bestIdx = i;

   TradeCandidate c = g_candidates[bestIdx];
   ScoreBreakdown s = g_scores[bestIdx];
   ENUM_EXEC_MODE mode = ScoreToMode(s.finalScore, g_cfg);
   if(mode == MODE_PAUSED) return;

   // TODO integrate ExecutionManager with trailing mode + partial-TP ratios:
   //   - TRAIL_FIXED    -> InpTrailingFixedPoints
   //   - TRAIL_ATR      -> InpTrailingAtrMult * ATR(InpAtrPeriod)
   //   - TRAIL_PERCENT  -> InpTrailingPercent
   //   - partial TPs at InpPartialTp1/2/3Ratio
   // Minimal stub: log only, no order send yet.
   CLogger::Instance().Warn("OPT exec " + c.strategy_id +
                            " final=" + DoubleStr(s.finalScore, 2) +
                            " mode=" + EnumToString(mode) +
                            " trail=" + EnumToString(InpTrailingMode));
}