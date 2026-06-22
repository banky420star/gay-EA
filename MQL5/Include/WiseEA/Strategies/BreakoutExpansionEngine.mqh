#ifndef WISEEA_BREAKOUTEXPANSIONENGINE_MQH
#define WISEEA_BREAKOUTEXPANSIONENGINE_MQH

#include "IStrategy.mqh"
#include "../Core/Logger.mqh"

class CBreakoutExpansionEngine : public IStrategy
{
private:
   string m_symbol;
   int    m_hBands;
   int    m_hATR;
   int    m_hMa;

   double BufAt(int handle, int buffer, int shift)
   {
      double b[];
      ArraySetAsSeries(b, true);
      if(CopyBuffer(handle, buffer, shift, 1, b) < 1) return 0.0;
      return b[0];
   }

   double AtrAt(int shift)
   {
      double b[];
      ArraySetAsSeries(b, true);
      if(CopyBuffer(m_hATR, 0, shift, 1, b) < 1) return 0.0;
      return b[0];
   }

   double AtrPercentile(int lookback, double cur)
   {
      double b[];
      ArraySetAsSeries(b, true);
      if(CopyBuffer(m_hATR, 0, 0, lookback, b) < lookback) return 50.0;
      int below = 0;
      for(int i = 1; i < lookback; i++) if(b[i] < cur) below++;
      return 100.0 * (double)below / (double)(lookback - 1);
   }

   bool BarsOk(int count) { return Bars(m_symbol, PERIOD_CURRENT) >= count; }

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
   CBreakoutExpansionEngine()
   {
      m_symbol = "";
      m_hBands = INVALID_HANDLE;
      m_hATR   = INVALID_HANDLE;
      m_hMa    = INVALID_HANDLE;
   }

   ~CBreakoutExpansionEngine() { Deinit(); }

   bool Init(string symbol, const SConfig &cfg)
   {
      m_symbol = symbol;
      m_hBands = iBands(symbol, PERIOD_CURRENT, 20, 0, 2.0, PRICE_CLOSE);
      m_hATR   = iATR(symbol, PERIOD_CURRENT, cfg.atr_period);
      m_hMa    = iMA(symbol, PERIOD_CURRENT, 20, 0, MODE_SMA, PRICE_CLOSE);
      if(m_hBands == INVALID_HANDLE || m_hATR == INVALID_HANDLE || m_hMa == INVALID_HANDLE)
      {
         CLogger::Instance().Error("breakout_expansion init failed for " + symbol);
         return false;
      }
      return true;
   }

   void Deinit()
   {
      if(m_hBands != INVALID_HANDLE) { IndicatorRelease(m_hBands); m_hBands = INVALID_HANDLE; }
      if(m_hATR   != INVALID_HANDLE) { IndicatorRelease(m_hATR);   m_hATR   = INVALID_HANDLE; }
      if(m_hMa    != INVALID_HANDLE) { IndicatorRelease(m_hMa);    m_hMa    = INVALID_HANDLE; }
   }

   string            Id()             { return STRAT_BREAKOUT_EXPANSION; }
   ENUM_MARKET_STATE PreferredState() { return STATE_BREAKOUT_EXPANSION; }

   bool CanTradeNow(const ENUM_MARKET_STATE state, const SConfig &cfg)
   {
      if(state != STATE_BREAKOUT_EXPANSION) return false;
      return BarsOk(50);
   }

   TradeCandidate Evaluate(const string symbol, const ENUM_MARKET_STATE state, const SConfig &cfg)
   {
      TradeCandidate out; EmptyCandidate(out);
      if(m_symbol != symbol) return out;
      if(!CanTradeNow(state, cfg)) return out;

      double upper = BufAt(m_hBands, 1, 0);
      double lower = BufAt(m_hBands, 2, 0);
      double mid   = BufAt(m_hBands, 0, 0);
      double atr0  = AtrAt(0);
      double atr1  = AtrAt(1);
      if(upper <= 0.0 || lower <= 0.0 || atr0 <= 0.0) return out;

      double atrPct = AtrPercentile(50, atr0);
      bool atrRising = (atr0 > atr1) && (atrPct >= 60.0);
      double width = (upper - lower) / mid;
      double widthPrev = (BufAt(m_hBands, 1, 5) - BufAt(m_hBands, 2, 5)) / BufAt(m_hBands, 0, 5);
      bool compressed = (widthPrev <= width * 0.9) || (widthPrev <= 0.02);

      double o[], cl[], hi[], lo[];
      ArraySetAsSeries(o, true); ArraySetAsSeries(cl, true);
      ArraySetAsSeries(hi, true); ArraySetAsSeries(lo, true);
      if(CopyOpen(symbol, PERIOD_CURRENT, 0, 25, o)  < 25) return out;
      if(CopyClose(symbol, PERIOD_CURRENT, 0, 25, cl) < 25) return out;
      if(CopyHigh(symbol, PERIOD_CURRENT, 0, 25, hi) < 25) return out;
      if(CopyLow(symbol, PERIOD_CURRENT, 0, 25, lo)  < 25) return out;

      long vol[];
      ArraySetAsSeries(vol, true);
      if(CopyTickVolume(symbol, PERIOD_CURRENT, 0, 25, vol) < 25) return out;
      long volAvg = 0;
      for(int i = 1; i <= 20; i++) volAvg += vol[i];
      volAvg /= 20;
      bool volExpands = (vol[0] > volAvg * 1.2);

      double spread = (SymbolInfoInteger(symbol, SYMBOL_SPREAD) != 0) ? (double)SymbolInfoInteger(symbol, SYMBOL_SPREAD) : 0.0;
      if(spread > cfg.max_spread_points) return out;

      double recentHigh = hi[1];
      double recentLow  = lo[1];
      for(int i = 1; i <= 10; i++) { if(hi[i] > recentHigh) recentHigh = hi[i]; if(lo[i] < recentLow) recentLow = lo[i]; }

      double body = MathAbs(cl[0] - o[0]);
      double range = hi[0] - lo[0];
      double bodyRatio = (range > 0.0) ? body / range : 0.0;
      bool strongBody = (bodyRatio >= 0.6);

      double point = SymbolInfoDouble(symbol, SYMBOL_POINT);
      double sl_atr_mult = 1.0;
      double tp_atr_mult = 2.5;

      if(!atrRising || !strongBody || !volExpands) return out;

      bool breakUp = (cl[0] > recentHigh) && (cl[0] > upper);
      bool breakDn = (cl[0] < recentLow)  && (cl[0] < lower);

      if(breakUp && compressed)
      {
         double entry = cl[0];
         double sl    = MathMax(recentLow, mid) - atr0 * 0.2;
         if(sl >= entry) sl = entry - atr0 * sl_atr_mult;
         double tp    = entry + atr0 * tp_atr_mult;
         double score = 55.0;
         score += MathMin(20.0, (atrPct - 60.0) * 0.5);
         score += MathMin(15.0, bodyRatio * 15.0);
         score += MathMin(10.0, (double)vol[0] / (double)volAvg * 5.0);
         if(score > 100.0) score = 100.0;
         if(score < 0.0)   score = 0.0;
         string reason = "breakout expansion buy: width=" + DoubleToString(width, 4) +
                         " atrPct=" + DoubleToString(atrPct, 1) +
                         " bodyR=" + DoubleToString(bodyRatio, 2) +
                         " volx=" + DoubleToString((double)vol[0] / (double)volAvg, 2);
         BuildCandidate(out, +1, entry, sl, tp, score, reason);
         return out;
      }

      if(breakDn && compressed)
      {
         double entry = cl[0];
         double sl    = MathMin(recentHigh, mid) + atr0 * 0.2;
         if(sl <= entry) sl = entry + atr0 * sl_atr_mult;
         double tp    = entry - atr0 * tp_atr_mult;
         double score = 55.0;
         score += MathMin(20.0, (atrPct - 60.0) * 0.5);
         score += MathMin(15.0, bodyRatio * 15.0);
         score += MathMin(10.0, (double)vol[0] / (double)volAvg * 5.0);
         if(score > 100.0) score = 100.0;
         if(score < 0.0)   score = 0.0;
         string reason = "breakout expansion sell: width=" + DoubleToString(width, 4) +
                         " atrPct=" + DoubleToString(atrPct, 1) +
                         " bodyR=" + DoubleToString(bodyRatio, 2) +
                         " volx=" + DoubleToString((double)vol[0] / (double)volAvg, 2);
         BuildCandidate(out, -1, entry, sl, tp, score, reason);
         return out;
      }

      return out;
   }
};

#endif