#ifndef WISEEA_TRENDPULLBACKENGINE_MQH
#define WISEEA_TRENDPULLBACKENGINE_MQH

#include "IStrategy.mqh"
#include "../Core/Logger.mqh"

class CTrendPullbackEngine : public IStrategy
{
private:
   string m_symbol;
   int    m_hEMAfast;
   int    m_hEMAslow;
   int    m_hADX;
   int    m_hATR;
   int    m_hRSI;

   double BufLast(int handle, int shift)
   {
      double b[];
      ArraySetAsSeries(b, true);
      if(CopyBuffer(handle, 0, shift, 1, b) < 1) return 0.0;
      return b[0];
   }

   double AdxLast(int shift)
   {
      double b[];
      ArraySetAsSeries(b, true);
      if(CopyBuffer(m_hADX, 0, shift, 1, b) < 1) return 0.0;
      return b[0];
   }

   double AtrLast(int shift)
   {
      double b[];
      ArraySetAsSeries(b, true);
      if(CopyBuffer(m_hATR, 0, shift, 1, b) < 1) return 0.0;
      return b[0];
   }

   double RsiLast(int shift)
   {
      double b[];
      ArraySetAsSeries(b, true);
      if(CopyBuffer(m_hRSI, 0, shift, 1, b) < 1) return 0.0;
      return b[0];
   }

   bool BarsOk(int count)
   {
      return Bars(m_symbol, PERIOD_CURRENT) >= count;
   }

   double SwingLow(int lookback)
   {
      double low[];
      ArraySetAsSeries(low, true);
      if(CopyLow(m_symbol, PERIOD_CURRENT, 0, lookback, low) < lookback) return 0.0;
      double v = low[0];
      for(int i = 1; i < lookback; i++) if(low[i] < v) v = low[i];
      return v;
   }

   double SwingHigh(int lookback)
   {
      double high[];
      ArraySetAsSeries(high, true);
      if(CopyHigh(m_symbol, PERIOD_CURRENT, 0, lookback, high) < lookback) return 0.0;
      double v = high[0];
      for(int i = 1; i < lookback; i++) if(high[i] > v) v = high[i];
      return v;
   }

   void BuildCandidate(TradeCandidate &c, int dir, double entry, double sl, double tp, double score, string reason)
   {
      c.strategy_id = Id();
      c.symbol      = m_symbol;
      c.direction   = dir;
      c.entry       = entry;
      c.sl          = sl;
      c.tp          = tp;
      c.rr          = (sl > 0.0 && entry != sl) ? MathAbs(entry - tp) / MathAbs(entry - sl) : 0.0;
      c.raw_score   = score;
      c.reason      = reason;
      c.time        = TimeCurrent();
   }

public:
   CTrendPullbackEngine()
   {
      m_symbol    = "";
      m_hEMAfast  = INVALID_HANDLE;
      m_hEMAslow  = INVALID_HANDLE;
      m_hADX      = INVALID_HANDLE;
      m_hATR      = INVALID_HANDLE;
      m_hRSI      = INVALID_HANDLE;
   }

   ~CTrendPullbackEngine() { Deinit(); }

   bool Init(string symbol, const SConfig &cfg)
   {
      m_symbol    = symbol;
      m_hEMAfast  = iMA(symbol, PERIOD_CURRENT, cfg.ema_fast, 0, MODE_EMA, PRICE_CLOSE);
      m_hEMAslow  = iMA(symbol, PERIOD_CURRENT, cfg.ema_slow, 0, MODE_EMA, PRICE_CLOSE);
      m_hADX      = iADX(symbol, PERIOD_CURRENT, 14);
      m_hATR      = iATR(symbol, PERIOD_CURRENT, cfg.atr_period);
      m_hRSI      = iRSI(symbol, PERIOD_CURRENT, cfg.rsi_period, PRICE_CLOSE);
      if(m_hEMAfast == INVALID_HANDLE || m_hEMAslow == INVALID_HANDLE ||
         m_hADX == INVALID_HANDLE || m_hATR == INVALID_HANDLE || m_hRSI == INVALID_HANDLE)
      {
         CLogger::Instance().Error("trend_pullback init failed for " + symbol);
         return false;
      }
      return true;
   }

   void Deinit()
   {
      if(m_hEMAfast != INVALID_HANDLE) { IndicatorRelease(m_hEMAfast); m_hEMAfast = INVALID_HANDLE; }
      if(m_hEMAslow != INVALID_HANDLE) { IndicatorRelease(m_hEMAslow); m_hEMAslow = INVALID_HANDLE; }
      if(m_hADX     != INVALID_HANDLE) { IndicatorRelease(m_hADX);     m_hADX     = INVALID_HANDLE; }
      if(m_hATR     != INVALID_HANDLE) { IndicatorRelease(m_hATR);     m_hATR     = INVALID_HANDLE; }
      if(m_hRSI     != INVALID_HANDLE) { IndicatorRelease(m_hRSI);     m_hRSI     = INVALID_HANDLE; }
   }

   string            Id()             { return STRAT_TREND_PULLBACK; }
   ENUM_MARKET_STATE PreferredState() { return STATE_TREND; }

   bool CanTradeNow(const ENUM_MARKET_STATE state, const SConfig &cfg)
   {
      if(state != STATE_TREND) return false;
      return BarsOk(20);
   }

   TradeCandidate Evaluate(const string symbol, const ENUM_MARKET_STATE state, const SConfig &cfg)
   {
      TradeCandidate out; EmptyCandidate(out);
      if(m_symbol != symbol) return out;
      if(!CanTradeNow(state, cfg)) return out;

      double emaF0 = BufLast(m_hEMAfast, 0);
      double emaF1 = BufLast(m_hEMAfast, 1);
      double emaS0 = BufLast(m_hEMAslow, 0);
      double emaS1 = BufLast(m_hEMAslow, 1);
      double adx   = AdxLast(0);
      double atr   = AtrLast(0);
      double rsi   = RsiLast(0);
      if(emaF0 <= 0.0 || emaS0 <= 0.0 || atr <= 0.0) return out;

      double o[], cl[], lo[], hi[];
      ArraySetAsSeries(o, true); ArraySetAsSeries(cl, true);
      ArraySetAsSeries(lo, true); ArraySetAsSeries(hi, true);
      if(CopyOpen(symbol, PERIOD_CURRENT, 0, 3, o)  < 3) return out;
      if(CopyClose(symbol, PERIOD_CURRENT, 0, 3, cl) < 3) return out;
      if(CopyLow(symbol, PERIOD_CURRENT, 0, 3, lo)  < 3) return out;
      if(CopyHigh(symbol, PERIOD_CURRENT, 0, 3, hi) < 3) return out;

      double point  = SymbolInfoDouble(symbol, SYMBOL_POINT);
      double spread = (SymbolInfoInteger(symbol, SYMBOL_SPREAD) != 0) ? (double)SymbolInfoInteger(symbol, SYMBOL_SPREAD) : 0.0;
      if(spread > cfg.max_spread_points) return out;

      double pullback_zone = atr * 0.5;
      double R_mult = 2.0;
      double sl_atr_mult = 1.2;

      bool trendUp    = (emaF0 > emaS0) && (emaF0 > emaF1) && (emaS0 > emaS1);
      bool trendDown  = (emaF0 < emaS0) && (emaF0 < emaF1) && (emaS0 < emaS1);
      bool adxOk      = (adx >= cfg.adx_threshold);
      if(!adxOk) return out;

      if(trendUp)
      {
         bool pulledBack = (lo[1] <= emaF0 + pullback_zone) && (cl[1] >= emaF0 - pullback_zone * 0.25);
         bool rsiReset   = (rsi >= 40.0 && rsi <= 62.0);
         bool bullCandle = (cl[0] > o[0]) && (cl[0] > cl[1]) && (cl[0] > emaF0);
         if(!pulledBack || !rsiReset || !bullCandle) return out;

         double swing = SwingLow(10);
         double sl_swing = (swing > 0.0) ? swing - atr * 0.2 : 0.0;
         double sl_atr   = cl[0] - atr * sl_atr_mult;
         double sl  = MathMin(sl_swing, sl_atr);
         if(sl >= cl[0]) sl = cl[0] - atr * sl_atr_mult;
         double tp  = cl[0] + (cl[0] - sl) * R_mult;
         double dist_to_ema = MathAbs(lo[1] - emaF0) / atr;
         double score = 50.0;
         score += MathMin(20.0, (adx - cfg.adx_threshold) * 1.0);
         score += MathMin(15.0, 15.0 - dist_to_ema * 10.0);
         score += MathMin(10.0, (cl[0] - o[0]) / point * 0.05);
         score += MathMin(5.0,  (rsi - 40.0) * 0.25);
         if(score > 100.0) score = 100.0;
         if(score < 0.0)   score = 0.0;
         string reason = "trend pullback buy: emaUp adx=" + DoubleToString(adx, 1) +
                         " rsi=" + DoubleToString(rsi, 1) + " pullbackDist=" + DoubleToString(dist_to_ema, 2);
         BuildCandidate(out, +1, cl[0], sl, tp, score, reason);
         return out;
      }

      if(trendDown)
      {
         bool pulledBack = (hi[1] >= emaF0 - pullback_zone) && (cl[1] <= emaF0 + pullback_zone * 0.25);
         bool rsiReset   = (rsi >= 38.0 && rsi <= 60.0);
         bool bearCandle = (cl[0] < o[0]) && (cl[0] < cl[1]) && (cl[0] < emaF0);
         if(!pulledBack || !rsiReset || !bearCandle) return out;

         double swing = SwingHigh(10);
         double sl_swing = (swing > 0.0) ? swing + atr * 0.2 : 0.0;
         double sl_atr   = cl[0] + atr * sl_atr_mult;
         double sl  = MathMax(sl_swing, sl_atr);
         if(sl <= cl[0]) sl = cl[0] + atr * sl_atr_mult;
         double tp  = cl[0] - (sl - cl[0]) * R_mult;
         double dist_to_ema = MathAbs(hi[1] - emaF0) / atr;
         double score = 50.0;
         score += MathMin(20.0, (adx - cfg.adx_threshold) * 1.0);
         score += MathMin(15.0, 15.0 - dist_to_ema * 10.0);
         score += MathMin(10.0, (o[0] - cl[0]) / point * 0.05);
         score += MathMin(5.0,  (60.0 - rsi) * 0.25);
         if(score > 100.0) score = 100.0;
         if(score < 0.0)   score = 0.0;
         string reason = "trend pullback sell: emaDown adx=" + DoubleToString(adx, 1) +
                         " rsi=" + DoubleToString(rsi, 1) + " pullbackDist=" + DoubleToString(dist_to_ema, 2);
         BuildCandidate(out, -1, cl[0], sl, tp, score, reason);
         return out;
      }

      return out;
   }
};

#endif