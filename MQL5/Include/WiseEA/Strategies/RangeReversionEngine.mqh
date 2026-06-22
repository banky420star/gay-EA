#ifndef WISEEA_RANGEREVERSIONENGINE_MQH
#define WISEEA_RANGEREVERSIONENGINE_MQH

#include "IStrategy.mqh"
#include "../Core/Logger.mqh"

class CRangeReversionEngine : public IStrategy
{
private:
   string m_symbol;
   int    m_hBands;
   int    m_hADX;
   int    m_hATR;
   int    m_hRSI;

   double BufAt(int handle, int buffer, int shift)
   {
      double b[];
      ArraySetAsSeries(b, true);
      if(CopyBuffer(handle, buffer, shift, 1, b) < 1) return 0.0;
      return b[0];
   }

   double AdxAt(int shift)
   {
      double b[];
      ArraySetAsSeries(b, true);
      if(CopyBuffer(m_hADX, 0, shift, 1, b) < 1) return 0.0;
      return b[0];
   }

   double AtrAt(int shift)
   {
      double b[];
      ArraySetAsSeries(b, true);
      if(CopyBuffer(m_hATR, 0, shift, 1, b) < 1) return 0.0;
      return b[0];
   }

   double RsiAt(int shift)
   {
      double b[];
      ArraySetAsSeries(b, true);
      if(CopyBuffer(m_hRSI, 0, shift, 1, b) < 1) return 0.0;
      return b[0];
   }

   double AtrRatio(int lookback)
   {
      double b[];
      ArraySetAsSeries(b, true);
      if(CopyBuffer(m_hATR, 0, 0, lookback, b) < lookback) return 1.0;
      double avg = 0.0;
      for(int i = 1; i < lookback; i++) avg += b[i];
      avg /= (lookback - 1);
      return (avg > 0.0) ? b[0] / avg : 1.0;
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
   CRangeReversionEngine()
   {
      m_symbol = "";
      m_hBands = INVALID_HANDLE;
      m_hADX   = INVALID_HANDLE;
      m_hATR   = INVALID_HANDLE;
      m_hRSI   = INVALID_HANDLE;
   }

   ~CRangeReversionEngine() { Deinit(); }

   bool Init(string symbol, const SConfig &cfg)
   {
      m_symbol = symbol;
      m_hBands = iBands(symbol, PERIOD_CURRENT, 20, 0, 2.0, PRICE_CLOSE);
      m_hADX   = iADX(symbol, PERIOD_CURRENT, 14);
      m_hATR   = iATR(symbol, PERIOD_CURRENT, cfg.atr_period);
      m_hRSI   = iRSI(symbol, PERIOD_CURRENT, cfg.rsi_period, PRICE_CLOSE);
      if(m_hBands == INVALID_HANDLE || m_hADX == INVALID_HANDLE ||
         m_hATR == INVALID_HANDLE || m_hRSI == INVALID_HANDLE)
      {
         CLogger::Instance().Error("range_reversion init failed for " + symbol);
         return false;
      }
      return true;
   }

   void Deinit()
   {
      if(m_hBands != INVALID_HANDLE) { IndicatorRelease(m_hBands); m_hBands = INVALID_HANDLE; }
      if(m_hADX   != INVALID_HANDLE) { IndicatorRelease(m_hADX);   m_hADX   = INVALID_HANDLE; }
      if(m_hATR   != INVALID_HANDLE) { IndicatorRelease(m_hATR);   m_hATR   = INVALID_HANDLE; }
      if(m_hRSI   != INVALID_HANDLE) { IndicatorRelease(m_hRSI);   m_hRSI   = INVALID_HANDLE; }
   }

   string            Id()             { return STRAT_RANGE_REVERSION; }
   ENUM_MARKET_STATE PreferredState() { return STATE_RANGE; }

   bool CanTradeNow(const ENUM_MARKET_STATE state, const SConfig &cfg)
   {
      if(state != STATE_RANGE) return false;
      return BarsOk(30);
   }

   TradeCandidate Evaluate(const string symbol, const ENUM_MARKET_STATE state, const SConfig &cfg)
   {
      TradeCandidate out; EmptyCandidate(out);
      if(m_symbol != symbol) return out;
      if(state == STATE_BREAKOUT_EXPANSION || state == STATE_UNSAFE_VOLATILITY) return out;
      if(!CanTradeNow(state, cfg)) return out;

      double upper = BufAt(m_hBands, 1, 0);
      double lower = BufAt(m_hBands, 2, 0);
      double mid   = BufAt(m_hBands, 0, 0);
      double adx   = AdxAt(0);
      double atr   = AtrAt(0);
      double rsi0  = RsiAt(0);
      double rsi1  = RsiAt(1);
      if(upper <= 0.0 || lower <= 0.0 || atr <= 0.0) return out;

      double o[], cl[], hi[], lo[];
      ArraySetAsSeries(o, true); ArraySetAsSeries(cl, true);
      ArraySetAsSeries(hi, true); ArraySetAsSeries(lo, true);
      if(CopyOpen(symbol, PERIOD_CURRENT, 0, 3, o)  < 3) return out;
      if(CopyClose(symbol, PERIOD_CURRENT, 0, 3, cl) < 3) return out;
      if(CopyHigh(symbol, PERIOD_CURRENT, 0, 3, hi) < 3) return out;
      if(CopyLow(symbol, PERIOD_CURRENT, 0, 3, lo)  < 3) return out;

      double spread = (SymbolInfoInteger(symbol, SYMBOL_SPREAD) != 0) ? (double)SymbolInfoInteger(symbol, SYMBOL_SPREAD) : 0.0;
      if(spread > cfg.max_spread_points) return out;

      bool adxWeak = (adx < cfg.adx_threshold) && (adx < 25.0);
      if(!adxWeak) return out;

      double atrRatio = AtrRatio(20);
      bool noAtrExpansion = (atrRatio <= 1.15);
      if(!noAtrExpansion) return out;

      double bandWidth = (upper - lower);
      double tp_atr_mult = 1.5;
      double sl_atr_mult = 1.0;

      bool nearLower = (lo[0] <= lower + atr * 0.25);
      bool nearUpper = (hi[0] >= upper - atr * 0.25);
      bool rsiTurningUp = (rsi0 > rsi1) && (rsi0 < 45.0);
      bool rsiTurningDn = (rsi0 < rsi1) && (rsi0 > 55.0);
      bool rejectionLowWick = (cl[0] > lo[0] + (hi[0] - lo[0]) * 0.5) && (lo[0] < lower);
      bool rejectionUpWick  = (cl[0] < hi[0] - (hi[0] - lo[0]) * 0.5) && (hi[0] > upper);

      if(nearLower && rsiTurningUp && rejectionLowWick)
      {
         double entry = cl[0];
         double sl    = lower - atr * sl_atr_mult;
         if(sl >= entry) sl = entry - atr * sl_atr_mult;
         double tp    = mid + (mid - lower) * 0.5;
         if(tp <= entry) tp = entry + atr * tp_atr_mult;
         double score = 50.0;
         score += MathMin(15.0, (25.0 - adx) * 0.6);
         score += MathMin(15.0, (45.0 - rsi0) * 0.3);
         score += MathMin(10.0, MathAbs(cl[0] - lo[0]) / atr * 10.0);
         score += MathMin(10.0, (1.15 - atrRatio) * 50.0);
         if(score > 100.0) score = 100.0;
         if(score < 0.0)   score = 0.0;
         string reason = "range reversion buy: adx=" + DoubleToString(adx, 1) +
                         " rsi=" + DoubleToString(rsi0, 1) +
                         " atrRatio=" + DoubleToString(atrRatio, 2);
         BuildCandidate(out, +1, entry, sl, tp, score, reason);
         return out;
      }

      if(nearUpper && rsiTurningDn && rejectionUpWick)
      {
         double entry = cl[0];
         double sl    = upper + atr * sl_atr_mult;
         if(sl <= entry) sl = entry + atr * sl_atr_mult;
         double tp    = mid - (upper - mid) * 0.5;
         if(tp >= entry) tp = entry - atr * tp_atr_mult;
         double score = 50.0;
         score += MathMin(15.0, (25.0 - adx) * 0.6);
         score += MathMin(15.0, (rsi0 - 55.0) * 0.3);
         score += MathMin(10.0, MathAbs(hi[0] - cl[0]) / atr * 10.0);
         score += MathMin(10.0, (1.15 - atrRatio) * 50.0);
         if(score > 100.0) score = 100.0;
         if(score < 0.0)   score = 0.0;
         string reason = "range reversion sell: adx=" + DoubleToString(adx, 1) +
                         " rsi=" + DoubleToString(rsi0, 1) +
                         " atrRatio=" + DoubleToString(atrRatio, 2);
         BuildCandidate(out, -1, entry, sl, tp, score, reason);
         return out;
      }

      return out;
   }
};

#endif