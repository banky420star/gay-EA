#ifndef WISEEA_DIVERGENCEREVERSALENGINE_MQH
#define WISEEA_DIVERGENCEREVERSALENGINE_MQH

#include "IStrategy.mqh"
#include "../Core/Logger.mqh"

class CDivergenceReversalEngine : public IStrategy
{
private:
   string m_symbol;
   int    m_hRSI;
   int    m_hATR;
   int    m_confirmBars;

   double RsiAt(int shift)
   {
      double b[];
      ArraySetAsSeries(b, true);
      if(CopyBuffer(m_hRSI, 0, shift, 1, b) < 1) return 0.0;
      return b[0];
   }

   double AtrAt(int shift)
   {
      double b[];
      ArraySetAsSeries(b, true);
      if(CopyBuffer(m_hATR, 0, shift, 1, b) < 1) return 0.0;
      return b[0];
   }

   bool BarsOk(int count) { return Bars(m_symbol, PERIOD_CURRENT) >= count; }

   int FindPivotLow(int startShift, int lookback)
   {
      double lo[];
      ArraySetAsSeries(lo, true);
      if(CopyLow(m_symbol, PERIOD_CURRENT, startShift, lookback, lo) < lookback) return -1;
      for(int i = 2; i < lookback - 2; i++)
      {
         if(lo[i] < lo[i-1] && lo[i] < lo[i-2] && lo[i] < lo[i+1] && lo[i] < lo[i+2])
            return startShift + i;
      }
      return -1;
   }

   int FindPivotHigh(int startShift, int lookback)
   {
      double hi[];
      ArraySetAsSeries(hi, true);
      if(CopyHigh(m_symbol, PERIOD_CURRENT, startShift, lookback, hi) < lookback) return -1;
      for(int i = 2; i < lookback - 2; i++)
      {
         if(hi[i] > hi[i-1] && hi[i] > hi[i-2] && hi[i] > hi[i+1] && hi[i] > hi[i+2])
            return startShift + i;
      }
      return -1;
   }

   void BuildCandidate(TradeCandidate &c, int dir, double entry, double sl, double tp, double score, string reason)
   {
      c.strategy_id = Id();
      c.symbol      = m_symbol;
      c.direction   = dir;
      c.entry       = entry;
      c.sl          = sl;
      c.tp          = tp;
      c.rr          = (sl != entry) ? MathAbs(entry - tp) / MathAbs(entry - sl) : 0.0;
      c.raw_score   = score;
      c.reason      = reason;
      c.time        = TimeCurrent();
   }

public:
   CDivergenceReversalEngine()
   {
      m_symbol      = "";
      m_hRSI        = INVALID_HANDLE;
      m_hATR        = INVALID_HANDLE;
      m_confirmBars = 3;
   }

   ~CDivergenceReversalEngine() { Deinit(); }

   bool Init(string symbol, const SConfig &cfg)
   {
      m_symbol      = symbol;
      m_confirmBars = 3;
      m_hRSI        = iRSI(symbol, PERIOD_CURRENT, cfg.rsi_period, PRICE_CLOSE);
      m_hATR        = iATR(symbol, PERIOD_CURRENT, cfg.atr_period);
      if(m_hRSI == INVALID_HANDLE || m_hATR == INVALID_HANDLE)
      {
         CLogger::Instance().Error("divergence_reversal init failed for " + symbol);
         return false;
      }
      return true;
   }

   void Deinit()
   {
      if(m_hRSI != INVALID_HANDLE) { IndicatorRelease(m_hRSI); m_hRSI = INVALID_HANDLE; }
      if(m_hATR != INVALID_HANDLE) { IndicatorRelease(m_hATR); m_hATR = INVALID_HANDLE; }
   }

   string            Id()             { return STRAT_DIVERGENCE_REVERSAL; }
   ENUM_MARKET_STATE PreferredState() { return STATE_REVERSAL_ZONE; }

   bool CanTradeNow(const ENUM_MARKET_STATE state, const SConfig &cfg)
   {
      if(state != STATE_REVERSAL_ZONE) return false;
      return BarsOk(60);
   }

   TradeCandidate Evaluate(const string symbol, const ENUM_MARKET_STATE state, const SConfig &cfg)
   {
      TradeCandidate out; EmptyCandidate(out);
      if(m_symbol != symbol) return out;
      if(!CanTradeNow(state, cfg)) return out;

      int startShift = m_confirmBars;
      int pivotLo = FindPivotLow(startShift, 30);
      int pivotHi = FindPivotHigh(startShift, 30);
      double atr0 = AtrAt(0);
      if(atr0 <= 0.0) return out;

      double o[], cl[], lo[], hi[];
      ArraySetAsSeries(o, true); ArraySetAsSeries(cl, true);
      ArraySetAsSeries(lo, true); ArraySetAsSeries(hi, true);
      if(CopyOpen(symbol, PERIOD_CURRENT, 0, 40, o)  < 40) return out;
      if(CopyClose(symbol, PERIOD_CURRENT, 0, 40, cl) < 40) return out;
      if(CopyLow(symbol, PERIOD_CURRENT, 0, 40, lo)  < 40) return out;
      if(CopyHigh(symbol, PERIOD_CURRENT, 0, 40, hi) < 40) return out;

      double spread = (SymbolInfoInteger(symbol, SYMBOL_SPREAD) != 0) ? (double)SymbolInfoInteger(symbol, SYMBOL_SPREAD) : 0.0;
      if(spread > cfg.max_spread_points) return out;

      double atrAvg = 0.0;
      for(int i = 1; i <= 20; i++) atrAvg += AtrAt(i);
      atrAvg /= 20.0;
      bool atrCalm = (atr0 <= atrAvg * 1.6);
      if(!atrCalm) return out;

      double minRR = 1.5;
      double sl_atr_mult = 1.2;
      double R_mult = 2.0;

      if(pivotLo > 0)
      {
         int p2 = FindPivotLow(pivotLo + 5, 30);
         if(p2 > 0)
         {
            double price1 = lo[pivotLo];
            double price2 = lo[p2];
            double rsi1   = RsiAt(pivotLo);
            double rsi2   = RsiAt(p2);
            bool bullDiv = (price1 < price2) && (rsi1 > rsi2);
            if(bullDiv)
            {
               double sweptLow = MathMin(lo[1], lo[2]);
               bool swept = (lo[1] < price1) || (lo[2] < price1);
               bool reclaimed = (cl[0] > sweptLow) && (cl[0] > o[0]);
               if(swept && reclaimed)
               {
                  double entry = cl[0];
                  double sl    = sweptLow - atr0 * 0.2;
                  if(sl >= entry) sl = entry - atr0 * sl_atr_mult;
                  double tp    = entry + (entry - sl) * R_mult;
                  double rr    = (entry - sl) > 0.0 ? (tp - entry) / (entry - sl) : 0.0;
                  if(rr < minRR) return out;
                  double rsiDiv = rsi1 - rsi2;
                  double score = 55.0;
                  score += MathMin(20.0, rsiDiv * 2.0);
                  score += MathMin(15.0, (price2 - price1) / atr0 * 10.0);
                  score += MathMin(10.0, (cl[0] - o[0]) / atr0 * 10.0);
                  if(score > 100.0) score = 100.0;
                  if(score < 0.0)   score = 0.0;
                  string reason = "divergence reversal buy: pivotLo=" + IntegerToString(pivotLo) +
                                  " rsiDiv=" + DoubleToString(rsiDiv, 2) +
                                  " rr=" + DoubleToString(rr, 2);
                  BuildCandidate(out, +1, entry, sl, tp, score, reason);
                  return out;
               }
            }
         }
      }

      if(pivotHi > 0)
      {
         int p2 = FindPivotHigh(pivotHi + 5, 30);
         if(p2 > 0)
         {
            double price1 = hi[pivotHi];
            double price2 = hi[p2];
            double rsi1   = RsiAt(pivotHi);
            double rsi2   = RsiAt(p2);
            bool bearDiv = (price1 > price2) && (rsi1 < rsi2);
            if(bearDiv)
            {
               double sweptHigh = MathMax(hi[1], hi[2]);
               bool swept = (hi[1] > price1) || (hi[2] > price1);
               bool reclaimed = (cl[0] < sweptHigh) && (cl[0] < o[0]);
               if(swept && reclaimed)
               {
                  double entry = cl[0];
                  double sl    = sweptHigh + atr0 * 0.2;
                  if(sl <= entry) sl = entry + atr0 * sl_atr_mult;
                  double tp    = entry - (sl - entry) * R_mult;
                  double rr    = (sl - entry) > 0.0 ? (entry - tp) / (sl - entry) : 0.0;
                  if(rr < minRR) return out;
                  double rsiDiv = rsi2 - rsi1;
                  double score = 55.0;
                  score += MathMin(20.0, rsiDiv * 2.0);
                  score += MathMin(15.0, (price1 - price2) / atr0 * 10.0);
                  score += MathMin(10.0, (o[0] - cl[0]) / atr0 * 10.0);
                  if(score > 100.0) score = 100.0;
                  if(score < 0.0)   score = 0.0;
                  string reason = "divergence reversal sell: pivotHi=" + IntegerToString(pivotHi) +
                                  " rsiDiv=" + DoubleToString(rsiDiv, 2) +
                                  " rr=" + DoubleToString(rr, 2);
                  BuildCandidate(out, -1, entry, sl, tp, score, reason);
                  return out;
               }
            }
         }
      }

      return out;
   }
};

#endif