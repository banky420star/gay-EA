#property strict
#property version   "1.00"
#property copyright "WiseEA"
#property link      ""

//+------------------------------------------------------------------+
//| WiseEA_Test                                                      |
//| Role: strategy-tester execution. Runs the full WiseEA pipeline   |
//| AND executes trades, with verbose per-tick logging for the MT5   |
//| Strategy Tester. StrictMode adds hard assertions that reject     |
//| any candidate with invalid SL, lot rounding to zero, or final    |
//| score below cfg.full_risk_threshold. Integrates the ML stack     |
//| (CMLModelManager + CDirectorGate + CCriticScorer) with a dummy   |
//| fallback when real models are unavailable. On Deinit, writes a  |
//| test report CSV with profit factor, drawdown, avg R, trade       |
//| counts, blocked count, ML confidence distribution, and           |
//| per-strategy profit breakdown.                                   |
//+------------------------------------------------------------------+

#include <WiseEA/Core/Types.mqh>
#include <WiseEA/Core/Utils.mqh>
#include <WiseEA/Core/Logger.mqh>
#include <WiseEA/Core/Config.mqh>
#include <WiseEA/Core/ScoreMath.mqh>
#include <WiseEA/ML/MLModelManager.mqh>
#include <WiseEA/ML/DirectorGate.mqh>
#include <WiseEA/ML/CriticScorer.mqh>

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

input bool   InpStrictMode              = true;   // Strict assertions: reject invalid SL, zero-lot, sub-threshold score
input bool   InpRequireML               = true;   // Require real ML models (fall back to dummy with WARN if unavailable)

#define TEST_MAX_CANDIDATES 16

SConfig            g_cfg;
ENUM_EXEC_MODE     g_mode  = MODE_LIVE;
ENUM_MARKET_STATE  g_state = STATE_DEAD_MARKET;

TradeCandidate     g_candidates[TEST_MAX_CANDIDATES];
ScoreBreakdown     g_scores[TEST_MAX_CANDIDATES];
int                g_candidateCount = 0;

CMLModelManager    g_mlManager;
CDirectorGate      g_director;
CCriticScorer      g_critic;
bool               g_mlDummyMode = true;
bool               g_mlReady     = false;

double             g_confidences[];
int                g_blockedCount = 0;
int                g_approvedCount = 0;
datetime           g_eaStartTime = 0;

int OnInit()
{
   g_cfg.Load();
   ApplyInputsToConfig(g_cfg);
   CLogger::Instance().SetSource("WiseEA_Test");
   CLogger::Instance().SetLevel(LVL_DEBUG);

   g_eaStartTime = TimeCurrent();

   if(InpRequireML)
   {
      if(g_mlManager.Init(false))
      {
         g_mlDummyMode = false;
         g_mlReady = true;
         CLogger::Instance().Info("ML models loaded (article mode)");
      }
      else
      {
         g_mlDummyMode = true;
         g_mlReady = g_mlManager.Init(true);
         CLogger::Instance().Warn("ML models unavailable; falling back to dummy predictor");
      }
   }
   else
   {
      g_mlDummyMode = true;
      g_mlReady = g_mlManager.Init(true);
      CLogger::Instance().Info("ML dummy mode (InpRequireML=false)");
   }

   CLogger::Instance().Info("WiseEA_Test init strict=" + (InpStrictMode ? "1" : "0") +
                            " require_ml=" + (InpRequireML ? "1" : "0") +
                            " ml_ready=" + (g_mlReady ? "1" : "0") +
                            " ml_dummy=" + (g_mlDummyMode ? "1" : "0"));
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   CLogger::Instance().Info("WiseEA_Test deinit reason=" + IntegerToString(reason));
   WriteTestReport();
}

void OnTick()
{
   DetectMarketState();
   GenerateCandidates();
   ScoreCandidates();
   ApplyRiskGovernor();
   ExecuteBestCandidate();
   UpdateStrategyHealth();
}

void OnTrade()
{
   HistorySelect(0, TimeCurrent());
   CLogger::Instance().Info("OnTrade: deals=" + IntegerToString(HistoryDealsTotal()) +
                            " positions=" + IntegerToString(PositionsTotal()));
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

//+------------------------------------------------------------------+
//| Pipeline stubs - wire to real engines when ready.                |
//+------------------------------------------------------------------+
void DetectMarketState()
{
   // TODO integrate CMarketStateEngine (EMA fast/slope, ADX, ATR-vs-range)
   g_state = STATE_TREND;
   CLogger::Instance().Debug("DetectMarketState -> " + EnumToString(g_state));
}

void GenerateCandidates()
{
   // TODO integrate StrategyEngine multi-strategy candidate generation
   g_candidateCount = 0;
   CLogger::Instance().Debug("GenerateCandidates count=" + IntegerToString(g_candidateCount));
}

void ScoreCandidates()
{
   // TODO integrate ScoringEngine (signal/regime/health/exec/risk sub-scores)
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
      CLogger::Instance().Info("Score[" + IntegerToString(i) + "] " + g_candidates[i].strategy_id +
                               " signal=" + DoubleStr(sb.signal, 2) +
                               " regime=" + DoubleStr(sb.regime_fit, 2) +
                               " health=" + DoubleStr(sb.strategy_health, 2) +
                               " exec=" + DoubleStr(sb.execution, 2) +
                               " risk=" + DoubleStr(sb.risk_state, 2) +
                               " FINAL=" + DoubleStr(sb.finalScore, 2));
   }
}

void ApplyRiskGovernor()
{
   // TODO integrate RiskGovernor (daily/weekly drawdown, spread, free-margin)
   g_mode = ScoreToMode((g_candidateCount > 0) ? g_scores[0].finalScore : 0.0, g_cfg);
   CLogger::Instance().Debug("ApplyRiskGovernor mode=" + EnumToString(g_mode));
}

void ExecuteBestCandidate()
{
   if(g_candidateCount <= 0)
   {
      CLogger::Instance().Debug("Execute: no candidates");
      return;
   }

   int bestIdx = 0;
   for(int i = 1; i < g_candidateCount; i++)
      if(g_scores[i].finalScore > g_scores[bestIdx].finalScore) bestIdx = i;

   TradeCandidate c = g_candidates[bestIdx];
   ScoreBreakdown s = g_scores[bestIdx];

   if(InpStrictMode && !StrictGatePasses(c, s))
   {
      g_blockedCount++;
      CLogger::Instance().Warn("DENIED (strict) " + c.strategy_id +
                               " final=" + DoubleStr(s.finalScore, 2) +
                               " sl=" + DoubleStr(c.sl, 5) +
                               " entry=" + DoubleStr(c.entry, 5));
      return;
   }

   ENUM_EXEC_MODE mode = ScoreToMode(s.finalScore, g_cfg);
   if(mode == MODE_PAUSED)
   {
      g_blockedCount++;
      CLogger::Instance().Info("DENIED (mode=PAUSED) " + c.strategy_id +
                               " final=" + DoubleStr(s.finalScore, 2));
      return;
   }

   // ML gate
   MLDecision ml;
   ZeroMemory(ml);
   AccountSnapshot acc;
   ZeroMemory(acc);
   acc.balance        = AccountInfoDouble(ACCOUNT_BALANCE);
   acc.equity         = AccountInfoDouble(ACCOUNT_EQUITY);
   acc.free_margin    = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
   acc.floating_profit= AccountInfoDouble(ACCOUNT_PROFIT);
   StrategyHealth health;
   ZeroMemory(health);

   double feat[];
   ArrayResize(feat, 0);
   ml = g_mlManager.Predict(c, feat, acc, health);

   string blockReason;
   if(!g_director.Approve(c, ml, blockReason))
   {
      g_blockedCount++;
      CLogger::Instance().Warn("DENIED (director) " + c.strategy_id +
                               " reason=" + blockReason +
                               " dir_score=" + DoubleStr(ml.director_score, 2) +
                               " critic=" + DoubleStr(ml.critic_score, 2) +
                               " confidence=" + DoubleStr(ml.confidence, 3));
      return;
   }

   double symPoint = SymbolInfoDouble(c.symbol, SYMBOL_POINT);
   if(symPoint <= 0.0) symPoint = _Point;
   double slDistPts = MathAbs(c.entry - c.sl) / symPoint;
   double lot = ComputeLot(c.symbol, slDistPts, g_cfg.risk_percent);
   if(lot <= 0.0)
   {
      g_blockedCount++;
      CLogger::Instance().Warn("DENIED (lot=0) " + c.strategy_id);
      return;
   }

   // Approved: record confidence for the report distribution
   ArrayResize(g_confidences, g_approvedCount + 1);
   g_confidences[g_approvedCount] = ml.confidence;
   g_approvedCount++;

   // TODO integrate ExecutionManager (order send, SL/TP tagging, partial-TP scheduling)
   CLogger::Instance().Info("APPROVED " + c.strategy_id +
                            " dir=" + IntegerToString(c.direction) +
                            " lot=" + DoubleStr(lot, 2) +
                            " entry=" + DoubleStr(c.entry, 5) +
                            " sl=" + DoubleStr(c.sl, 5) +
                            " tp=" + DoubleStr(c.tp, 5) +
                            " final=" + DoubleStr(s.finalScore, 2) +
                            " mode=" + EnumToString(mode) +
                            " ml_conf=" + DoubleStr(ml.confidence, 3) +
                            " ml_action=" + IntegerToString((int)ml.action) +
                            " ml_dummy=" + (g_mlDummyMode ? "1" : "0"));
}

void UpdateStrategyHealth()
{
   // TODO integrate StrategyHealthTracker (rolling 20-trade stats, quarantine logic)
   CLogger::Instance().Debug("UpdateStrategyHealth stub");
}

//+------------------------------------------------------------------+
//| Strict gate - hard assertions for tester hygiene.                |
//+------------------------------------------------------------------+
bool StrictGatePasses(const TradeCandidate &c, const ScoreBreakdown &s)
{
   if(c.sl <= 0.0)
   {
      CLogger::Instance().Warn("Strict fail: SL non-positive");
      return false;
   }
   if(c.direction > 0 && c.sl >= c.entry)
   {
      CLogger::Instance().Warn("Strict fail: long SL >= entry");
      return false;
   }
   if(c.direction < 0 && c.sl <= c.entry)
   {
      CLogger::Instance().Warn("Strict fail: short SL <= entry");
      return false;
   }
   if(s.finalScore < g_cfg.full_risk_threshold)
   {
      CLogger::Instance().Warn("Strict fail: final " + DoubleStr(s.finalScore, 2) +
                               " < full_risk " + DoubleStr(g_cfg.full_risk_threshold, 2));
      return false;
   }
   double symPoint = SymbolInfoDouble(c.symbol, SYMBOL_POINT);
   if(symPoint <= 0.0) symPoint = _Point;
   double slDistPts = MathAbs(c.entry - c.sl) / symPoint;
   double lot = ComputeLot(c.symbol, slDistPts, g_cfg.risk_percent);
   if(lot <= 0.0)
   {
      CLogger::Instance().Warn("Strict fail: lot rounds to zero");
      return false;
   }
   return true;
}

// ComputeLot uses per-symbol point and tick value, not the chart's _Point,
// so multi-symbol candidates size risk correctly.
double ComputeLot(const string sym, double sl_distance_points, double risk_percent)
{
   if(sl_distance_points <= 0.0) return 0.0;
   double equity   = AccountInfoDouble(ACCOUNT_EQUITY);
   double riskCash = equity * risk_percent / 100.0;
   double tv       = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_VALUE);
   double ts       = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE);
   double pt       = SymbolInfoDouble(sym, SYMBOL_POINT);
   if(ts <= 0.0 || pt <= 0.0) return 0.0;
   double tvPerPt  = tv * (pt / ts);
   if(tvPerPt <= 0.0) return 0.0;
   double lot      = riskCash / (sl_distance_points * tvPerPt);
   double step     = SymbolInfoDouble(sym, SYMBOL_VOLUME_STEP);
   double minLot   = SymbolInfoDouble(sym, SYMBOL_VOLUME_MIN);
   double maxLot   = SymbolInfoDouble(sym, SYMBOL_VOLUME_MAX);
   if(step > 0.0) lot = MathFloor(lot / step) * step;
   if(lot < minLot) lot = 0.0;
   if(lot > maxLot) lot = maxLot;
   return lot;
}

//+------------------------------------------------------------------+
//| Test report                                                      |
//+------------------------------------------------------------------+
void WriteTestReport()
{
   string tfStr = EnumToString(_Period);
   string tsStr = TimeToString(TimeCurrent(), TIME_DATE);
   StringReplace(tsStr, ".", "");
   string safeSym = _Symbol;
   StringReplace(safeSym, ".", "_");
   StringReplace(safeSym, "/", "_");
   StringReplace(safeSym, " ", "_");
   string path = "WiseEA\\reports\\test_" + safeSym + "_" + tfStr + "_" + tsStr + ".csv";

   int h = FileOpen(path, FILE_WRITE|FILE_CSV|FILE_ANSI, ',');
   if(h == INVALID_HANDLE)
   {
      CLogger::Instance().Error("Test report open failed: " + path);
      return;
   }

   double profitFactor = 0.0;
   double maxDD        = 0.0;
   double avgR         = 0.0;
   int    tradeCount   = 0;

   if(MQLInfoInteger(MQL_TESTER))
   {
      profitFactor = TesterStatistics(STAT_PROFIT_FACTOR);
      maxDD        = TesterStatistics(STAT_EQUITY_DD);
      tradeCount   = (int)TesterStatistics(STAT_TRADES);
      double profit = TesterStatistics(STAT_PROFIT);
      if(tradeCount > 0)
      {
         double equity   = AccountInfoDouble(ACCOUNT_EQUITY);
         double riskUnit = equity * g_cfg.risk_percent / 100.0;
         if(riskUnit > 0.0) avgR = profit / ((double)tradeCount * riskUnit);
      }
   }
   else
   {
      ComputeMetricsFromHistory(profitFactor, maxDD, avgR, tradeCount);
   }

   double confMean = 0.0, confMed = 0.0, confP10 = 0.0, confP90 = 0.0;
   ComputeConfidenceStats(confMean, confMed, confP10, confP90);

   FileWriteString(h, "metric,value\n");
   FileWriteString(h, "profit_factor,"     + DoubleStr(profitFactor, 4) + "\n");
   FileWriteString(h, "max_drawdown,"      + DoubleStr(maxDD, 2) + "\n");
   FileWriteString(h, "average_r,"         + DoubleStr(avgR, 4) + "\n");
   FileWriteString(h, "trade_count,"       + IntegerToString(tradeCount) + "\n");
   FileWriteString(h, "blocked_count,"     + IntegerToString(g_blockedCount) + "\n");
   FileWriteString(h, "approved_count,"    + IntegerToString(g_approvedCount) + "\n");
   FileWriteString(h, "ml_dummy_mode,"     + (g_mlDummyMode ? "1" : "0") + "\n");
   FileWriteString(h, "ml_required,"       + (InpRequireML ? "1" : "0") + "\n");
   FileWriteString(h, "ml_conf_mean,"      + DoubleStr(confMean, 4) + "\n");
   FileWriteString(h, "ml_conf_median,"    + DoubleStr(confMed, 4) + "\n");
   FileWriteString(h, "ml_conf_p10,"       + DoubleStr(confP10, 4) + "\n");
   FileWriteString(h, "ml_conf_p90,"       + DoubleStr(confP90, 4) + "\n");
   FileWriteString(h, "----,----\n");
   WritePerStrategyProfit(h);

   FileClose(h);
   CLogger::Instance().Info("Test report written: " + path +
                            " trades=" + IntegerToString(tradeCount) +
                            " blocked=" + IntegerToString(g_blockedCount) +
                            " approved=" + IntegerToString(g_approvedCount));
}

void ComputeMetricsFromHistory(double &profitFactor, double &maxDD,
                               double &avgR, int &tradeCount)
{
   if(!HistorySelect(g_eaStartTime, TimeCurrent() + 1))
   {
      profitFactor = 0.0; maxDD = 0.0; avgR = 0.0; tradeCount = 0;
      return;
   }
   int deals = HistoryDealsTotal();
   double grossProfit = 0.0;
   double grossLoss   = 0.0;
   double sumProfit   = 0.0;
   double peak        = 0.0;
   double dd          = 0.0;
   int    closed      = 0;

   double equity   = AccountInfoDouble(ACCOUNT_EQUITY);
   double riskUnit = equity * g_cfg.risk_percent / 100.0;

   for(int i = 0; i < deals; i++)
   {
      ulong ticket = HistoryDealGetTicket(i);
      if(ticket == 0) continue;
      ENUM_DEAL_ENTRY entry = (ENUM_DEAL_ENTRY)HistoryDealGetInteger(ticket, DEAL_ENTRY);
      if(entry != DEAL_ENTRY_OUT && entry != DEAL_ENTRY_INOUT) continue;
      double profit = HistoryDealGetDouble(ticket, DEAL_PROFIT);
      sumProfit += profit;
      if(profit > 0.0) grossProfit += profit;
      else             grossLoss   += profit;
      closed++;
      if(sumProfit > peak) peak = sumProfit;
      double curDD = peak - sumProfit;
      if(curDD > dd) dd = curDD;
   }

   profitFactor = (grossLoss < 0.0) ? (grossProfit / (-grossLoss)) : (grossProfit > 0.0 ? 999.0 : 0.0);
   maxDD        = dd;
   tradeCount   = closed;
   if(closed > 0 && riskUnit > 0.0)
      avgR = sumProfit / ((double)closed * riskUnit);
   else
      avgR = 0.0;
}

void ComputeConfidenceStats(double &mean, double &median, double &p10, double &p90)
{
   int n = ArraySize(g_confidences);
   if(n <= 0)
   {
      mean = 0.0; median = 0.0; p10 = 0.0; p90 = 0.0;
      return;
   }

   double sorted[];
   ArrayResize(sorted, n);
   for(int i = 0; i < n; i++) sorted[i] = g_confidences[i];
   ArraySort(sorted);

   double sum = 0.0;
   for(int i = 0; i < n; i++) sum += sorted[i];
   mean = sum / (double)n;

   if(n % 2 == 1) median = sorted[n / 2];
   else           median = 0.5 * (sorted[n / 2 - 1] + sorted[n / 2]);

   int idx10 = (int)MathFloor(0.10 * (double)(n - 1));
   int idx90 = (int)MathFloor(0.90 * (double)(n - 1));
   if(idx10 < 0) idx10 = 0;
   if(idx90 >= n) idx90 = n - 1;
   p10 = sorted[idx10];
   p90 = sorted[idx90];
}

void WritePerStrategyProfit(int h)
{
   if(!HistorySelect(g_eaStartTime, TimeCurrent() + 1))
   {
      FileWriteString(h, "strategy_id,profit,trades\n");
      return;
   }

   string ids[];
   double profits[];
   int    counts[];
   int    unique = 0;
   ArrayResize(ids, 0);
   ArrayResize(profits, 0);
   ArrayResize(counts, 0);

   int deals = HistoryDealsTotal();
   for(int i = 0; i < deals; i++)
   {
      ulong ticket = HistoryDealGetTicket(i);
      if(ticket == 0) continue;
      ENUM_DEAL_ENTRY entry = (ENUM_DEAL_ENTRY)HistoryDealGetInteger(ticket, DEAL_ENTRY);
      if(entry != DEAL_ENTRY_OUT && entry != DEAL_ENTRY_INOUT) continue;
      string sid = HistoryDealGetString(ticket, DEAL_COMMENT);
      if(StringLen(sid) == 0) sid = "unknown";
      double profit = HistoryDealGetDouble(ticket, DEAL_PROFIT);

      int found = -1;
      for(int k = 0; k < unique; k++)
         if(ids[k] == sid) { found = k; break; }
      if(found < 0)
      {
         ArrayResize(ids,      unique + 1);
         ArrayResize(profits,  unique + 1);
         ArrayResize(counts,   unique + 1);
         ids[unique]     = sid;
         profits[unique] = 0.0;
         counts[unique]  = 0;
         found = unique;
         unique++;
      }
      profits[found] += profit;
      counts[found]  += 1;
   }

   FileWriteString(h, "strategy_id,profit,trades\n");
   for(int k = 0; k < unique; k++)
      FileWriteString(h, ids[k] + "," +
                      DoubleStr(profits[k], 2) + "," +
                      IntegerToString(counts[k]) + "\n");
   if(unique == 0)
      FileWriteString(h, "none,0.00,0\n");
}