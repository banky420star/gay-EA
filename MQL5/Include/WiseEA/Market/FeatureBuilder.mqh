#ifndef WISEEA_FEATUREBUILDER_MQH
#define WISEEA_FEATUREBUILDER_MQH

#include <WiseEA/Core/Types.mqh>
#include <WiseEA/Core/Logger.mqh>

#define WISE_HISTORY_BARS 64
#define WISE_BAR_DESCR 24

class CFeatureBuilder
{
private:
   string             m_symbol;
   ENUM_TIMEFRAMES    m_tf;
   int                m_hAtr;
   int                m_hAdx;
   int                m_hRsi;
   int                m_hMaFast;
   int                m_hMaSlow;
   int                m_hBands;
   bool               m_inited;

   int AtrPeriod()     { return 14; }
   int AdxPeriod()     { return 14; }
   int RsiPeriod()     { return 14; }
   int EmaPeriodFast() { return 20; }
   int EmaPeriodSlow() { return 50; }
   int BandsPeriod()   { return 20; }
   int SlopeLookback() { return 5;  }
   int SessionLookback(){ return 24; }
   int RecentLookback() { return 20; }

   double SafeSlope(const double &buf[], int shift, int lookback, int bufLen)
   {
      int back = shift + lookback;
      if(back >= bufLen) back = bufLen - 1;
      if(back <= shift) return 0.0;
      return buf[shift] - buf[back];
   }

   double PercentileInWindow(const double &arr[], double v, int n)
   {
      if(n < 2) return 50.0;
      int below = 0;
      for(int i = 0; i < n; i++) if(arr[i] <= v) below++;
      return 100.0 * (double)below / (double)n;
   }

public:
   CFeatureBuilder()
   {
      m_symbol = "";
      m_tf = PERIOD_CURRENT;
      m_hAtr = INVALID_HANDLE;
      m_hAdx = INVALID_HANDLE;
      m_hRsi = INVALID_HANDLE;
      m_hMaFast = INVALID_HANDLE;
      m_hMaSlow = INVALID_HANDLE;
      m_hBands = INVALID_HANDLE;
      m_inited = false;
   }

   bool Init(string symbol, ENUM_TIMEFRAMES tf)
   {
      m_symbol = symbol;
      m_tf = tf;
      m_hAtr    = iATR(symbol, tf, AtrPeriod());
      m_hAdx    = iADX(symbol, tf, AdxPeriod());
      m_hRsi    = iRSI(symbol, tf, RsiPeriod(), PRICE_CLOSE);
      m_hMaFast = iMA(symbol, tf, EmaPeriodFast(), 0, MODE_EMA, PRICE_CLOSE);
      m_hMaSlow = iMA(symbol, tf, EmaPeriodSlow(), 0, MODE_EMA, PRICE_CLOSE);
      m_hBands  = iBands(symbol, tf, BandsPeriod(), 0, 2.0, PRICE_CLOSE);
      if(m_hAtr == INVALID_HANDLE || m_hAdx == INVALID_HANDLE ||
         m_hRsi == INVALID_HANDLE || m_hMaFast == INVALID_HANDLE ||
         m_hMaSlow == INVALID_HANDLE || m_hBands == INVALID_HANDLE)
      {
         CLogger::Instance().Error("FeatureBuilder: indicator init failed for " + symbol);
         return false;
      }
      m_inited = true;
      return true;
   }

   void Deinit()
   {
      if(m_hAtr != INVALID_HANDLE)    IndicatorRelease(m_hAtr);
      if(m_hAdx != INVALID_HANDLE)    IndicatorRelease(m_hAdx);
      if(m_hRsi != INVALID_HANDLE)    IndicatorRelease(m_hRsi);
      if(m_hMaFast != INVALID_HANDLE) IndicatorRelease(m_hMaFast);
      if(m_hMaSlow != INVALID_HANDLE) IndicatorRelease(m_hMaSlow);
      if(m_hBands != INVALID_HANDLE)  IndicatorRelease(m_hBands);
      m_hAtr = INVALID_HANDLE;
      m_hAdx = INVALID_HANDLE;
      m_hRsi = INVALID_HANDLE;
      m_hMaFast = INVALID_HANDLE;
      m_hMaSlow = INVALID_HANDLE;
      m_hBands = INVALID_HANDLE;
      m_inited = false;
   }

   bool BuildWindow(double &features[])
   {
      if(!m_inited) return false;

      int N = WISE_HISTORY_BARS;
      int total = N * WISE_BAR_DESCR;
      ArrayResize(features, total);
      ArrayInitialize(features, 0.0);

      int copyN = N + SessionLookback() + SlopeLookback() + 4;

      double op[], hi[], lo[], cl[];
      long tv[];
      datetime bt[];
      ArraySetAsSeries(op, true);
      ArraySetAsSeries(hi, true);
      ArraySetAsSeries(lo, true);
      ArraySetAsSeries(cl, true);
      ArraySetAsSeries(tv, true);
      ArraySetAsSeries(bt, true);
      if(CopyOpen(m_symbol, m_tf, 0, copyN, op) < copyN) return false;
      if(CopyHigh(m_symbol, m_tf, 0, copyN, hi) < copyN) return false;
      if(CopyLow(m_symbol, m_tf, 0, copyN, lo) < copyN) return false;
      if(CopyClose(m_symbol, m_tf, 0, copyN, cl) < copyN) return false;
      if(CopyTickVolume(m_symbol, m_tf, 0, copyN, tv) < copyN) return false;
      if(CopyTime(m_symbol, m_tf, 0, copyN, bt) < copyN) return false;

      double atrB[], adxB[], rsiB[], emaF[], emaS[], bandU[], bandL[], bandM[];
      ArraySetAsSeries(atrB, true);
      ArraySetAsSeries(adxB, true);
      ArraySetAsSeries(rsiB, true);
      ArraySetAsSeries(emaF, true);
      ArraySetAsSeries(emaS, true);
      ArraySetAsSeries(bandU, true);
      ArraySetAsSeries(bandL, true);
      ArraySetAsSeries(bandM, true);
      if(CopyBuffer(m_hAtr, 0, 0, copyN, atrB) < copyN) return false;
      if(CopyBuffer(m_hAdx, 0, 0, copyN, adxB) < copyN) return false;
      if(CopyBuffer(m_hRsi, 0, 0, copyN, rsiB) < copyN) return false;
      if(CopyBuffer(m_hMaFast, 0, 0, copyN, emaF) < copyN) return false;
      if(CopyBuffer(m_hMaSlow, 0, 0, copyN, emaS) < copyN) return false;
      if(CopyBuffer(m_hBands, 1, 0, copyN, bandU) < copyN) return false;
      if(CopyBuffer(m_hBands, 2, 0, copyN, bandL) < copyN) return false;
      if(CopyBuffer(m_hBands, 0, 0, copyN, bandM) < copyN) return false;

      double ranges[];
      ArrayResize(ranges, N);
      for(int i = 0; i < N; i++) ranges[i] = hi[i] - lo[i];

      double point = SymbolInfoDouble(m_symbol, SYMBOL_POINT);
      if(point <= 0.0) point = 0.00001;
      long spreadNow = SymbolInfoInteger(m_symbol, SYMBOL_SPREAD);
      double spreadPts = (double)spreadNow;

      double pi2 = 2.0 * 3.14159265358979323846;

      for(int shift = N - 1; shift >= 0; shift--)
      {
         int fi = (N - 1 - shift) * WISE_BAR_DESCR;
         int prior = shift + 1;
         if(prior >= copyN) return false;
         double prevClose = cl[prior];
         if(prevClose <= 0.0) return false;

         double oRet  = (op[shift] / prevClose) - 1.0;
         double hRet  = (hi[shift] / prevClose) - 1.0;
         double lRet  = (lo[shift] / prevClose) - 1.0;
         double range = hi[shift] - lo[shift];
         double body  = MathAbs(cl[shift] - op[shift]);
         double bodyRatio = (range > 0.0) ? body / range : 0.0;
         double upper = hi[shift] - MathMax(op[shift], cl[shift]);
         double lower = MathMin(op[shift], cl[shift]) - lo[shift];
         double upperWick = (range > 0.0) ? upper / range : 0.0;
         double lowerWick = (range > 0.0) ? lower / range : 0.0;
         double volChange = 0.0;
         if(tv[prior] > 0.0)
            volChange = ((double)tv[shift] - (double)tv[prior]) / (double)tv[prior];

         double atr = atrB[shift];
         double adx = adxB[shift];
         double rsi = rsiB[shift];
         double slopeF = SafeSlope(emaF, shift, SlopeLookback(), copyN);
         double slopeS = SafeSlope(emaS, shift, SlopeLookback(), copyN);
         double bWidth = bandU[shift] - bandL[shift];
         double bPos = (bWidth > 0.0) ? (cl[shift] - bandL[shift]) / bWidth : 0.5;

         double sessHi = hi[shift];
         double sessLo = lo[shift];
         for(int k = 1; k < SessionLookback() && shift + k < copyN; k++)
         {
            if(hi[shift + k] > sessHi) sessHi = hi[shift + k];
            if(lo[shift + k] < sessLo) sessLo = lo[shift + k];
         }
         double distSessHi = (atr > 0.0) ? (sessHi - cl[shift]) / atr : 0.0;
         double distSessLo = (atr > 0.0) ? (cl[shift] - sessLo) / atr : 0.0;

         double recHi = hi[shift];
         double recLo = lo[shift];
         for(int k = 1; k < RecentLookback() && shift + k < copyN; k++)
         {
            if(hi[shift + k] > recHi) recHi = hi[shift + k];
            if(lo[shift + k] < recLo) recLo = lo[shift + k];
         }
         double distRecHi = (atr > 0.0) ? (recHi - cl[shift]) / atr : 0.0;
         double distRecLo = (atr > 0.0) ? (cl[shift] - recLo) / atr : 0.0;

         double rangePct = PercentileInWindow(ranges, ranges[shift], N);
         double volPct   = PercentileInWindow(atrB,  atrB[shift],  N);

         MqlDateTime dt;
         TimeToStruct(bt[shift], dt);
         double todSin = MathSin(pi2 * (double)dt.hour / 24.0);

         features[fi + 0]  = oRet;
         features[fi + 1]  = hRet;
         features[fi + 2]  = lRet;
         features[fi + 3]  = bodyRatio;
         features[fi + 4]  = upperWick;
         features[fi + 5]  = lowerWick;
         features[fi + 6]  = volChange;
         features[fi + 7]  = spreadPts;
         features[fi + 8]  = atr;
         features[fi + 9]  = adx;
         features[fi + 10] = rsi;
         features[fi + 11] = slopeF;
         features[fi + 12] = slopeS;
         features[fi + 13] = bWidth;
         features[fi + 14] = bPos;
         features[fi + 15] = distSessHi;
         features[fi + 16] = distSessLo;
         features[fi + 17] = distRecHi;
         features[fi + 18] = distRecLo;
         features[fi + 19] = rangePct;
         features[fi + 20] = volPct;
         features[fi + 21] = 0.0;
         features[fi + 22] = 0.0;
         features[fi + 23] = todSin;
      }

      return true;
   }

   bool Inited() const { return m_inited; }
   string Symbol() const { return m_symbol; }
   ENUM_TIMEFRAMES Timeframe() const { return m_tf; }
};

#endif