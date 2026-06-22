#ifndef WISEEA_VOLATILITYSTATE_MQH
#define WISEEA_VOLATILITYSTATE_MQH

#include <WiseEA/Core/Types.mqh>
#include <WiseEA/Core/Config.mqh>

class CVolatilityState
{
private:
   string m_symbol;
   int    m_hAtr;
   int    m_hBands;
   int    m_bufLen;
   double m_atrBuf[];
   double m_widthBuf[];
   double m_spreadBuf[];
   double m_lastAtr;
   double m_lastWidth;
   double m_lastSpread;
   double m_lastAtrPct;
   double m_lastWidthPct;
   double m_lastSpreadPct;

   void Push(double &arr[], double v)
   {
      int n = ArraySize(arr);
      if(n >= m_bufLen)
      {
         for(int i = 0; i < n - 1; i++) arr[i] = arr[i + 1];
         arr[n - 1] = v;
      }
      else
      {
         ArrayResize(arr, n + 1);
         arr[n] = v;
      }
   }

   double PercentileOf(const double &arr[], double v)
   {
      int n = ArraySize(arr);
      if(n < 20) return 50.0;
      int below = 0;
      for(int i = 0; i < n; i++) if(arr[i] <= v) below++;
      return 100.0 * (double)below / (double)n;
   }

public:
   CVolatilityState()
   {
      m_symbol = "";
      m_hAtr = INVALID_HANDLE;
      m_hBands = INVALID_HANDLE;
      m_bufLen = 100;
      m_lastAtr = 0.0;
      m_lastWidth = 0.0;
      m_lastSpread = 0.0;
      m_lastAtrPct = 50.0;
      m_lastWidthPct = 50.0;
      m_lastSpreadPct = 50.0;
   }

   bool Init(const string symbol, const SConfig &cfg)
   {
      m_symbol = symbol;
      m_hAtr = iATR(symbol, PERIOD_CURRENT, cfg.atr_period);
      m_hBands = iBands(symbol, PERIOD_CURRENT, cfg.atr_period, 0, 2.0, PRICE_CLOSE);
      ArrayResize(m_atrBuf, 0);
      ArrayResize(m_widthBuf, 0);
      ArrayResize(m_spreadBuf, 0);
      if(m_hAtr == INVALID_HANDLE || m_hBands == INVALID_HANDLE) return false;
      return true;
   }

   void Deinit()
   {
      if(m_hAtr != INVALID_HANDLE) IndicatorRelease(m_hAtr);
      if(m_hBands != INVALID_HANDLE) IndicatorRelease(m_hBands);
      m_hAtr = INVALID_HANDLE;
      m_hBands = INVALID_HANDLE;
   }

   void Update(const string symbol, const SConfig &cfg)
   {
      if(m_symbol != symbol) return;
      double a[], up[], lo[];
      ArraySetAsSeries(a, true);
      ArraySetAsSeries(up, true);
      ArraySetAsSeries(lo, true);
      if(CopyBuffer(m_hAtr, 0, 0, 1, a) >= 1) m_lastAtr = a[0];
      if(CopyBuffer(m_hBands, 1, 0, 1, up) >= 1 &&
         CopyBuffer(m_hBands, 2, 0, 1, lo) >= 1)
      {
         m_lastWidth = up[0] - lo[0];
      }
      m_lastSpread = (double)SymbolInfoInteger(symbol, SYMBOL_SPREAD);

      Push(m_atrBuf, m_lastAtr);
      Push(m_widthBuf, m_lastWidth);
      Push(m_spreadBuf, m_lastSpread);

      m_lastAtrPct = PercentileOf(m_atrBuf, m_lastAtr);
      m_lastWidthPct = PercentileOf(m_widthBuf, m_lastWidth);
      m_lastSpreadPct = PercentileOf(m_spreadBuf, m_lastSpread);
   }

   bool IsUnsafe() const
   {
      if(m_lastSpreadPct >= 90.0) return true;
      if(m_lastAtrPct >= 95.0) return true;
      return false;
   }

   bool IsExpanding() const
   {
      return (m_lastAtrPct >= 70.0 && m_lastWidthPct >= 60.0);
   }

   double AtrPct()       const { return m_lastAtrPct; }
   double BandWidthPct() const { return m_lastWidthPct; }
   double SpreadPct()    const { return m_lastSpreadPct; }
   double LastAtr()      const { return m_lastAtr; }
   double LastWidth()    const { return m_lastWidth; }
   double LastSpread()   const { return m_lastSpread; }
};

#endif