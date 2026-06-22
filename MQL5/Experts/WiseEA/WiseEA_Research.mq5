#property strict
#property version   "1.00"

#property copyright "WiseEA"
#property link      ""

//+------------------------------------------------------------------+
//| WiseEA_Research                                                  |
//| Role: research / dataset harvest. On each new bar, builds the    |
//| 1536-dim feature window, generates candidates from all           |
//| strategies, simulates the forward outcome via CRewardEngine,     |
//| labels the regime via CRegimeLabels, and appends a row to        |
//| MQL5/Files/WiseEA/datasets/research_<symbol>_<tf>.csv. NEVER    |
//| executes a trade. Use on live or tester charts to harvest        |
//| training data for the encoder/director/critic models.           |
//+------------------------------------------------------------------+

#include <WiseEA/Core/Types.mqh>
#include <WiseEA/Core/Utils.mqh>
#include <WiseEA/Core/Logger.mqh>
#include <WiseEA/Core/Config.mqh>
#include <WiseEA/Core/ScoreMath.mqh>
#include <WiseEA/ML/RewardEngine.mqh>
#include <WiseEA/Market/FeatureBuilder.mqh>
#include <WiseEA/Market/RegimeLabels.mqh>

input string          InpSymbol        = "";              // Symbol (empty = current chart symbol)
input ENUM_TIMEFRAMES InpTimeframe     = PERIOD_CURRENT;  // Timeframe
input int             InpLogLevel      = LVL_INFO;        // Log verbosity (0=DEBUG,1=INFO,2=WARN,3=ERROR)
input int             InpBarsForward   = 24;              // Reward lookhead (bars forward)
input int             InpMaxSamples    = 100000;          // Max dataset rows before auto-stop

#define RESEARCH_MAX_CANDIDATES 16
#define RESEARCH_FEATURE_SIZE   (WISE_HISTORY_BARS * WISE_BAR_DESCR)

SConfig            g_cfg;
string             g_symbol;
ENUM_TIMEFRAMES    g_tf;
string             g_tfStr;
ENUM_MARKET_STATE  g_state = STATE_DEAD_MARKET;

TradeCandidate     g_candidates[RESEARCH_MAX_CANDIDATES];
ScoreBreakdown     g_scores[RESEARCH_MAX_CANDIDATES];
int                g_candidateCount = 0;

double             g_features[];
datetime           g_lastBarTime = 0;
int                g_sampleCount = 0;
bool               g_datasetCapped = false;
string             g_datasetPath;

CFeatureBuilder    g_featureBuilder;
CRegimeLabels      g_regimeLabels;
CRewardEngine      g_rewardEngine;

int OnInit()
{
   g_symbol = (StringLen(InpSymbol) > 0) ? InpSymbol : _Symbol;
   g_tf     = (InpTimeframe == PERIOD_CURRENT) ? _Period : InpTimeframe;
   g_tfStr  = EnumToString(g_tf);

   g_cfg.Load();

   CLogger::Instance().SetSource("WiseEA_Research");
   CLogger::Instance().SetLevel(InpLogLevel);
   CLogger::Instance().Info("WiseEA_Research init symbol=" + g_symbol +
                            " tf=" + g_tfStr +
                            " bars_forward=" + IntegerToString(InpBarsForward) +
                            " max_samples=" + IntegerToString(InpMaxSamples) +
                            " mode=OBSERVE_ONLY");

   g_regimeLabels.SetSymbol(g_symbol);
   if(!g_featureBuilder.Init(g_symbol, g_tf))
   {
      CLogger::Instance().Error("FeatureBuilder init failed; pipeline will skip feature writes");
   }

   string safeSym = g_symbol;
   StringReplace(safeSym, ".", "_");
   StringReplace(safeSym, "/", "_");
   StringReplace(safeSym, " ", "_");
   g_datasetPath = "WiseEA\\datasets\\research_" + safeSym + "_" + g_tfStr + ".csv";
   EnsureDatasetHeader();

   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   g_featureBuilder.Deinit();
   CLogger::Instance().Info("WiseEA_Research deinit reason=" + IntegerToString(reason) +
                            " samples_written=" + IntegerToString(g_sampleCount) +
                            (g_datasetCapped ? " (capped)" : ""));
}

void OnTick()
{
   if(g_datasetCapped) return;

   datetime curBar = iTime(g_symbol, g_tf, 0);
   if(curBar == 0) return;
   if(curBar == g_lastBarTime) return;
   g_lastBarTime = curBar;

   DetectMarketState();
   if(!BuildFeatureWindow()) return;
   GenerateCandidates();
   ScoreCandidates();
   LogCandidatesToDataset();
}

//+------------------------------------------------------------------+
//| Pipeline                                                         |
//+------------------------------------------------------------------+
void DetectMarketState()
{
   // TODO integrate CMarketStateEngine
   g_state = STATE_TREND;
   CLogger::Instance().Debug("DetectMarketState stub -> " + EnumToString(g_state));
}

bool BuildFeatureWindow()
{
   if(!g_featureBuilder.Inited()) return false;
   ArrayResize(g_features, RESEARCH_FEATURE_SIZE);
   ArrayInitialize(g_features, 0.0);
   if(!g_featureBuilder.BuildWindow(g_features))
   {
      CLogger::Instance().Warn("FeatureBuilder.BuildWindow failed; skipping bar");
      return false;
   }
   return true;
}

void GenerateCandidates()
{
   // TODO integrate StrategyEngine (trend_pullback, breakout_expansion, range_reversion,
   // divergence_reversal, vol_protection). Until then, emit one BUY and one SELL per
   // strategy_id with placeholder entry/sl/tp so the dataset has rows to harvest.
   g_candidateCount = 0;

   string ids[5];
   ids[0] = STRAT_TREND_PULLBACK;
   ids[1] = STRAT_BREAKOUT_EXPANSION;
   ids[2] = STRAT_RANGE_REVERSION;
   ids[3] = STRAT_DIVERGENCE_REVERSAL;
   ids[4] = STRAT_VOL_PROTECTION;

   double price = iClose(g_symbol, g_tf, 0);
   if(price <= 0.0)
   {
      CLogger::Instance().Warn("GenerateCandidates: no close price for " + g_symbol);
      return;
   }
   double point = SymbolInfoDouble(g_symbol, SYMBOL_POINT);
   if(point <= 0.0) point = 0.00001;
   double slDist = 100.0 * point;
   double tpDist = 200.0 * point;

   for(int s = 0; s < 5; s++)
   {
      for(int d = 0; d < 2; d++)
      {
         if(g_candidateCount >= RESEARCH_MAX_CANDIDATES) return;
         TradeCandidate c;
         c.strategy_id = ids[s];
         c.symbol      = g_symbol;
         c.direction   = (d == 0) ? 1 : -1;
         c.entry       = price;
         c.sl          = (d == 0) ? price - slDist : price + slDist;
         c.tp          = (d == 0) ? price + tpDist : price - tpDist;
         c.rr          = 2.0;
         c.raw_score   = 50.0;
         c.reason      = "research_stub";
         c.time        = iTime(g_symbol, g_tf, 0);
         g_candidates[g_candidateCount] = c;
         g_candidateCount++;
      }
   }
   CLogger::Instance().Debug("GenerateCandidates count=" + IntegerToString(g_candidateCount));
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

//+------------------------------------------------------------------+
//| Dataset CSV                                                      |
//+------------------------------------------------------------------+
void EnsureDatasetHeader()
{
   int h = FileOpen(g_datasetPath, FILE_READ|FILE_WRITE|FILE_CSV|FILE_ANSI, ',');
   if(h == INVALID_HANDLE)
   {
      CLogger::Instance().Warn("dataset open failed (will create on first write): " + g_datasetPath);
      return;
   }
   if(FileSize(h) == 0)
   {
      string header = "timestamp,symbol,timeframe,strategy_id,direction,entry,sl,tp,rr,raw_score";
      for(int i = 0; i < RESEARCH_FEATURE_SIZE; i++)
         header += ",f" + IntegerToString(i);
      header += ",reward,tp_before_sl,future_r,regime_label";
      FileWriteString(h, header + "\n");
   }
   FileClose(h);
}

void LogCandidatesToDataset()
{
   if(g_candidateCount <= 0) return;
   if(g_datasetCapped) return;

   int h = FileOpen(g_datasetPath, FILE_WRITE|FILE_READ|FILE_CSV|FILE_ANSI, ',');
   if(h == INVALID_HANDLE)
   {
      CLogger::Instance().Error("dataset write open failed: " + g_datasetPath);
      return;
   }
   FileSeek(h, 0, SEEK_END);

   datetime ts = TimeCurrent();
   string tsStr = TimeStr(ts);

   for(int i = 0; i < g_candidateCount; i++)
   {
      if(g_sampleCount >= InpMaxSamples)
      {
         g_datasetCapped = true;
         CLogger::Instance().Info("Dataset cap reached: " + IntegerToString(g_sampleCount));
         break;
      }

      TradeCandidate c = g_candidates[i];
      ENUM_WISE_DIRECTION dir = DirectionFromInt(c.direction);

      double reward = g_rewardEngine.CalculateReward(c.entry, c.sl, c.tp,
                                                     dir, InpBarsForward);
      int tpBeforeSl;
      if(reward >= 1.0)      tpBeforeSl = 1;
      else if(reward <= -1.0) tpBeforeSl = 0;
      else                   tpBeforeSl = -1;

      ENUM_MARKET_REGIME regime = g_regimeLabels.LabelFromFutureOutcome(
         c.entry, c.sl, c.tp, dir, InpBarsForward);

      string line = tsStr + "," +
                    g_symbol + "," +
                    g_tfStr + "," +
                    c.strategy_id + "," +
                    IntegerToString(c.direction) + "," +
                    DoubleStr(c.entry, 5) + "," +
                    DoubleStr(c.sl, 5) + "," +
                    DoubleStr(c.tp, 5) + "," +
                    DoubleStr(c.rr, 2) + "," +
                    DoubleStr(c.raw_score, 2);
      for(int f = 0; f < RESEARCH_FEATURE_SIZE; f++)
         line += "," + DoubleStr(g_features[f], 8);
      line += "," + DoubleStr(reward, 6);
      line += "," + IntegerToString(tpBeforeSl);
      line += "," + DoubleStr(reward, 6);
      line += "," + IntegerToString((int)regime);
      FileWriteString(h, line + "\n");
      g_sampleCount++;
   }
   FileClose(h);
   CLogger::Instance().Info("Research logged " + IntegerToString(g_candidateCount) +
                            " candidate(s); total=" + IntegerToString(g_sampleCount));
}