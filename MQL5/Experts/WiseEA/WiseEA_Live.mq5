#property strict
#property version   "1.00"
#property copyright "WiseEA"
#property link      ""

#include <WiseEA/Core/Types.mqh>
#include <WiseEA/Core/Utils.mqh>
#include <WiseEA/Core/Logger.mqh>
#include <WiseEA/Core/Config.mqh>
#include <WiseEA/Core/ScoreMath.mqh>

#include <WiseEA/Market/MarketStateEngine.mqh>
#include <WiseEA/Market/FeatureBuilder.mqh>

#include <WiseEA/Strategies/IStrategy.mqh>
#include <WiseEA/Strategies/TrendPullbackEngine.mqh>
#include <WiseEA/Strategies/BreakoutExpansionEngine.mqh>
#include <WiseEA/Strategies/RangeReversionEngine.mqh>
#include <WiseEA/Strategies/DivergenceReversalEngine.mqh>

#include <WiseEA/Scoring/TradeScorer.mqh>

#include <WiseEA/ML/MLTypes.mqh>
#include <WiseEA/ML/MLModelManager.mqh>
#include <WiseEA/ML/MLInputBuilder.mqh>
#include <WiseEA/ML/DirectorGate.mqh>
#include <WiseEA/ML/CriticScorer.mqh>

#include <WiseEA/Risk/RiskGovernor.mqh>
#include <WiseEA/Trade/ExecutionManager.mqh>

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

input double InpSignalWeight            = 0.30;
input double InpRegimeWeight            = 0.25;
input double InpHealthWeight            = 0.20;
input double InpExecWeight              = 0.15;
input double InpRiskWeight              = 0.10;

input double InpFullRiskThreshold       = 85.0;
input double InpNormalThreshold         = 75.0;
input double InpReducedThreshold        = 65.0;
input double InpWatchThreshold          = 50.0;

input int    InpAtrPeriod               = 14;
input double InpAdxThreshold            = 25.0;
input int    InpEmaFast                 = 20;
input int    InpEmaSlow                 = 50;
input int    InpRsiPeriod               = 14;

input bool   InpUseSessionFilter        = true;
input int    InpSessionStartHour        = 7;
input int    InpSessionEndHour          = 20;

input bool   InpRequireML               = false;
input bool   InpDummyML                 = true;
input int    InpMagic                   = 990100;

input double InpMinFinalScore           = 65.0;
input double InpMaxUnsafeProb           = 0.35;
input double InpMinDirectorScore        = 65.0;
input double InpMinCriticScore          = 55.0;

#define WISE_LIVE_SOURCE  "WiseEA_Live"
#define WISE_NUM_STRATEGIES 4
#define WISE_FEATURE_WINDOW_SIZE 1536

SConfig             g_cfg;
ENUM_EXEC_MODE      g_mode  = MODE_LIVE;
ENUM_MARKET_STATE   g_state = STATE_DEAD_MARKET;

CMarketStateEngine  g_market;
CFeatureBuilder     g_features;
CTradeScorer        g_scorer;
CMLModelManager     g_ml;
CDirectorGate       g_director;
CCriticScorer       g_critic;
CRiskGovernor       g_risk;
CExecutionManager   g_exec;

IStrategy*          g_strategies[WISE_NUM_STRATEGIES];

datetime            g_last_bar_time = 0;
string              g_symbol;

void CleanupResources()
{
   for(int i = 0; i < WISE_NUM_STRATEGIES; i++)
   {
      if(g_strategies[i] != NULL)
      {
         g_strategies[i].Deinit();
         delete g_strategies[i];
         g_strategies[i] = NULL;
      }
   }
   g_features.Deinit();
   g_market.Deinit();
}

int OnInit()
{
   g_cfg.Load();
   ApplyInputsToConfig(g_cfg);

   CLogger::Instance().SetSource(WISE_LIVE_SOURCE);
   CLogger::Instance().SetLevel(LVL_INFO);

   g_symbol = _Symbol;

   if(!g_market.Init(g_symbol, g_cfg))
   {
      CLogger::Instance().Error("OnInit: MarketStateEngine init failed");
      return INIT_FAILED;
   }
   g_features.Init(g_symbol, PERIOD_CURRENT);
   if(!g_ml.Init(InpDummyML))
   {
      CLogger::Instance().Error("OnInit: MLModelManager init failed");
      if(InpRequireML)
      {
         CleanupResources();
         return INIT_FAILED;
      }
   }
   if(InpRequireML && !g_ml.LoadModels())
   {
      CLogger::Instance().Error("OnInit: RequireML=true but models not loaded");
      CleanupResources();
      return INIT_FAILED;
   }

   g_strategies[0] = new CTrendPullbackEngine();
   g_strategies[1] = new CBreakoutExpansionEngine();
   g_strategies[2] = new CRangeReversionEngine();
   g_strategies[3] = new CDivergenceReversalEngine();

   for(int i = 0; i < WISE_NUM_STRATEGIES; i++)
   {
      if(g_strategies[i] == NULL)
      {
         CLogger::Instance().Error("OnInit: strategy alloc failed idx=" + IntegerToString(i));
         CleanupResources();
         return INIT_FAILED;
      }
      if(!g_strategies[i].Init(g_symbol, g_cfg))
      {
         CLogger::Instance().Error("OnInit: strategy init failed id=" + g_strategies[i].Id());
         CleanupResources();
         return INIT_FAILED;
      }
   }

   g_risk.Init();

   CLogger::Instance().Info("WiseEA_Live initialized symbol=" + g_symbol +
                            " magic=" + IntegerToString(InpMagic) +
                            " dummyML=" + IntegerToString(InpDummyML ? 1 : 0) +
                            " requireML=" + IntegerToString(InpRequireML ? 1 : 0));
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   CleanupResources();
   CLogger::Instance().Info("WiseEA_Live deinit reason=" + IntegerToString(reason));
}

void OnTick()
{
   if(!IsNewBar()) return;

   g_mode = g_risk.EvaluateMode(g_cfg);
   if(g_mode == MODE_PAUSED)
   {
      CLogger::Instance().Warn("OnTick: mode=PAUSED, skipping cycle");
      RenderDashboard("", "mode_paused", 0.0);
      return;
   }

   double features[];
   ArrayResize(features, WISE_FEATURE_WINDOW_SIZE);
   ArrayInitialize(features, 0.0);
   g_features.BuildWindow(features);

   g_state = g_market.Detect(g_symbol, g_cfg);
   CLogger::Instance().Debug("OnTick: state=" + g_market.StateName(g_state) +
                             " mode=" + IntegerToString((int)g_mode));

   AccountSnapshot acct = BuildAccountSnapshot();

   TradeCandidate best; EmptyCandidate(best);
   ScoreBreakdown bestScore; ZeroMemory(bestScore);
   MLDecision bestMl; ZeroMemory(bestMl);
   double bestFinal = -1.0;
   string bestBlockReason = "";

   for(int i = 0; i < WISE_NUM_STRATEGIES; i++)
   {
      if(g_strategies[i] == NULL) continue;
      if(!g_strategies[i].CanTradeNow(g_state, g_cfg))
      {
         CLogger::Instance().Debug("OnTick: strategy paused id=" + g_strategies[i].Id());
         continue;
      }

      TradeCandidate c = g_strategies[i].Evaluate(g_symbol, g_state, g_cfg);
      if(StringLen(c.strategy_id) == 0) continue;

      double spreadPts = SpreadPoints(c.symbol);
      ScoreBreakdown s = g_scorer.Score(c, g_state, PlaceholderHealth(c.strategy_id),
                                        g_cfg, spreadPts, 0.0);

      StrategyHealth hlth = BuildStrategyHealth(c.strategy_id);
      MLDecision ml = g_ml.Predict(c, features, acct, hlth);

      string blockReason = "";
      bool approved = g_director.Approve(c, ml, blockReason);
      if(!approved)
      {
         CLogger::Instance().Info("BLOCK strat=" + c.strategy_id +
                                  " dir=" + IntegerToString(c.direction) +
                                  " reason=" + blockReason +
                                  " " + g_scorer.Explain(s));
         continue;
      }

      if(InpRequireML && !ml.available)
      {
         CLogger::Instance().Warn("BLOCK strat=" + c.strategy_id + " reason=ml_required_unavailable");
         continue;
      }
      if(ml.unsafe_prob > InpMaxUnsafeProb)
      {
         CLogger::Instance().Warn("BLOCK strat=" + c.strategy_id +
                                  " reason=unsafe_prob:" + DoubleToString(ml.unsafe_prob, 2));
         continue;
      }
      if(ml.director_score < InpMinDirectorScore)
      {
         CLogger::Instance().Warn("BLOCK strat=" + c.strategy_id +
                                  " reason=director_score:" + DoubleToString(ml.director_score, 1));
         continue;
      }
      if(ml.critic_score < InpMinCriticScore)
      {
         CLogger::Instance().Warn("BLOCK strat=" + c.strategy_id +
                                  " reason=critic_score:" + DoubleToString(ml.critic_score, 1));
         continue;
      }

      double finalScore = g_critic.CombineFinalScore(c, ml, hlth, s.execution, s.risk_state);
      if(finalScore < InpMinFinalScore)
      {
         CLogger::Instance().Info("BLOCK strat=" + c.strategy_id +
                                  " reason=final_score:" + DoubleToString(finalScore, 1) +
                                  " < " + DoubleToString(InpMinFinalScore, 1));
         continue;
      }

      if(!ValidateCandidate(c))
      {
         CLogger::Instance().Warn("BLOCK strat=" + c.strategy_id + " reason=invalid_sl_tp_lot");
         continue;
      }

      CLogger::Instance().Info("SIGNAL strat=" + c.strategy_id +
                               " dir=" + IntegerToString(c.direction) +
                               " entry=" + DoubleToString(c.entry, _Digits) +
                               " sl=" + DoubleToString(c.sl, _Digits) +
                               " tp=" + DoubleToString(c.tp, _Digits) +
                               " rr=" + DoubleToString(c.rr, 2) +
                               " raw=" + DoubleToString(c.raw_score, 1) +
                               " final=" + DoubleToString(finalScore, 1) +
                               " ml[director=" + DoubleToString(ml.director_score, 1) +
                               " critic=" + DoubleToString(ml.critic_score, 1) +
                               " expR=" + DoubleToString(ml.expected_r, 2) +
                               " conf=" + DoubleToString(ml.confidence, 2) +
                               " unsafe=" + DoubleToString(ml.unsafe_prob, 2) + "]");

      if(finalScore > bestFinal)
      {
         best = c;
         bestScore = s;
         bestMl = ml;
         bestFinal = finalScore;
         bestBlockReason = "ok";
      }
   }

   if(StringLen(best.strategy_id) == 0)
   {
      RenderDashboard("", "no_candidate", 0.0);
      return;
   }

   g_risk.SetMarketContext(g_state, 0.0);
   string riskReason = "";
   bool riskOk = g_risk.Approve(best, bestScore, g_mode, g_cfg, riskReason);
   if(!riskOk)
   {
      CLogger::Instance().Warn("BLOCK strat=" + best.strategy_id +
                               " reason=risk:" + riskReason);
      RenderDashboard(best.strategy_id, "risk:" + riskReason, bestFinal);
      return;
   }

   ENUM_EXEC_MODE effectiveMode = g_mode;
   if(bestMl.risk_multiplier > 0.0 && bestMl.risk_multiplier < 1.0)
   {
      if(effectiveMode == MODE_LIVE) effectiveMode = MODE_REDUCED;
   }

   double lot = g_risk.Sizer().Size(best, bestScore, ToStats(BuildStrategyHealth(best.strategy_id)),
                                    effectiveMode, g_cfg,
                                    g_risk.Drawdown().CurrentDrawdownPct(),
                                    g_risk.LastSpreadPoints());
   if(lot <= 0.0)
   {
      CLogger::Instance().Warn("BLOCK strat=" + best.strategy_id + " reason=lot_zero");
      RenderDashboard(best.strategy_id, "lot_zero", bestFinal);
      return;
   }

   string execReason = "";
   bool opened = g_exec.Open(best, lot, g_cfg, execReason);
   if(!opened)
   {
      CLogger::Instance().Warn("EXEC_FAIL strat=" + best.strategy_id +
                               " reason=" + execReason);
      RenderDashboard(best.strategy_id, "exec:" + execReason, bestFinal);
      return;
   }

   CLogger::Instance().Info("TRADE strat=" + best.strategy_id +
                            " dir=" + IntegerToString(best.direction) +
                            " lot=" + DoubleToString(lot, 2) +
                            " final=" + DoubleToString(bestFinal, 1) +
                            " mode=" + IntegerToString((int)effectiveMode) +
                            " mlRisk=" + DoubleToString(bestMl.risk_multiplier, 2));

   RenderDashboard(best.strategy_id, "ok", bestFinal);
}

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
}

void OnTrade()
{
   CLogger::Instance().Info("OnTrade event received");
}

bool IsNewBar()
{
   datetime t = iTime(g_symbol, PERIOD_CURRENT, 0);
   if(t == 0) return false;
   if(t == g_last_bar_time) return false;
   g_last_bar_time = t;
   return true;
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
   c.use_session_filter        = InpUseSessionFilter;
   c.session_start_hour        = InpSessionStartHour;
   c.session_end_hour          = InpSessionEndHour;
}

double SpreadPoints(const string symbol)
{
   double bid = SymbolInfoDouble(symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(symbol, SYMBOL_ASK);
   double pt  = SymbolInfoDouble(symbol, SYMBOL_POINT);
   if(pt <= 0.0) return 0.0;
   double sp = (ask - bid) / pt;
   if(sp < 0.0) sp = -sp;
   return sp;
}

AccountSnapshot BuildAccountSnapshot()
{
   AccountSnapshot a;
   a.balance         = AccountInfoDouble(ACCOUNT_BALANCE);
   a.equity          = AccountInfoDouble(ACCOUNT_EQUITY);
   a.floating_profit = AccountInfoDouble(ACCOUNT_PROFIT);
   a.free_margin     = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
   a.drawdown_pct    = 0.0;
   if(a.balance > 0.0 && a.equity < a.balance)
      a.drawdown_pct = 100.0 * (a.balance - a.equity) / a.balance;
   return a;
}

StrategyHealth BuildStrategyHealth(const string id)
{
   StrategyHealth h;
   h.strategy_id         = id;
   h.trades_20           = 0;
   h.winrate_20          = 0.0;
   h.expectancy_20       = 0.0;
   h.profit_factor_20    = 0.0;
   h.drawdown_20         = 0.0;
   h.loss_streak         = 0;
   return h;
}

StrategyHealthStats ToStats(const StrategyHealth &h)
{
   StrategyHealthStats s;
   s.trades_20          = h.trades_20;
   s.winrate_20         = h.winrate_20;
   s.expectancy_20      = h.expectancy_20;
   s.profit_factor_20   = h.profit_factor_20;
   s.drawdown_20        = h.drawdown_20;
   s.average_r_20       = 0.0;
   s.loss_streak        = h.loss_streak;
   s.last_trade_time    = 0;
   s.status             = STRATEGY_ACTIVE;
   return s;
}

StrategyHealthStats PlaceholderHealth(const string id)
{
   return ToStats(BuildStrategyHealth(id));
}

bool ValidateCandidate(const TradeCandidate &c)
{
   if(c.direction == 0) return false;
   if(c.symbol == "") return false;
   if(c.sl <= 0.0) return false;
   if(c.tp <= 0.0) return false;
   if(c.entry <= 0.0) return false;
   double slDist = MathAbs(c.entry - c.sl);
   double tpDist = MathAbs(c.tp - c.entry);
   if(slDist <= 0.0) return false;
   if(tpDist <= 0.0) return false;
   return true;
}

void RenderDashboard(const string stratId, const string blockReason, double finalScore)
{
   string stateStr = g_market.StateName(g_state);
   string modeStr;
   switch(g_mode)
   {
      case MODE_LIVE:    modeStr = "LIVE"; break;
      case MODE_REDUCED: modeStr = "REDUCED"; break;
      case MODE_SAFE:    modeStr = "SAFE"; break;
      case MODE_PAUSED:  modeStr = "PAUSED"; break;
      default:           modeStr = "?"; break;
   }

   string line = "WiseEA_Live | " + stateStr + " | mode=" + modeStr +
                 " | best=" + stratId +
                 " | final=" + DoubleToString(finalScore, 1) +
                 " | block=" + blockReason;
   Comment(line);

   if(StringLen(stratId) > 0)
      CLogger::Instance().Debug("DASHBOARD " + line);
}