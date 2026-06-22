#ifndef WISEEA_RANGESTATE_MQH
#define WISEEA_RANGESTATE_MQH

#include <WiseEA/Core/Types.mqh>
#include <WiseEA/Core/Config.mqh>

class CRangeState
{
private:
   string m_symbol;
   int    m_hBands;
   int    m_hAdx;
   double m_lastUpper;
   double m_lastLower;
   double m_lastMiddle;
   double m_lastWidth;
   double m_lastEdge;
   double m_lastAdx;

   void LoadBands()
   {
      double up[], lo[], mid[];
      ArraySetAsSeries(up, true);
      ArraySetAsSeries(lo, true);
      ArraySetAsSeries(mid, true);
      if(CopyBuffer(m_hBands, 1, 0, 1, up) >= 1)   m_lastUpper  = up[0];
      if(CopyBuffer(m_hBands, 2, 0, 1, lo) >= 1)   m_lastLower  = lo[0];
      if(CopyBuffer(m_hBands, 0, 0, 1, mid) >= 1)  m_lastMiddle = mid[0];
      m_lastWidth = m_lastUpper - m_lastLower;
   }

   double MedianWidth(int lookback)
   {
      double up[], lo[];
      ArraySetAsSeries(up, true);
      ArraySetAsSeries(lo, true);
      if(CopyBuffer(m_hBands, 1, 0, lookback, up) < lookback) return 0.0;
      if(CopyBuffer(m_hBands, 2, 0, lookback, lo) < lookback) return 0.0;
      double w[];
      ArrayResize(w, lookback);
      for(int i = 0; i < lookback; i++) w[i] = up[i] - lo[i];
      ArraySort(w);
      return w[lookback / 2];
   }

public:
   CRangeState()
   {
      m_symbol = "";
      m_hBands = INVALID_HANDLE;
      m_hAdx = INVALID_HANDLE;
      m_lastUpper = 0.0;
      m_lastLower = 0.0;
      m_lastMiddle = 0.0;
      m_lastWidth = 0.0;
      m_lastEdge = 0.0;
      m_lastAdx = 0.0;
   }

   bool Init(const string symbol, const SConfig &cfg)
   {
      m_symbol = symbol;
      m_hBands = iBands(symbol, PERIOD_CURRENT, cfg.atr_period, 0, 2.0, PRICE_CLOSE);
      m_hAdx = iADX(symbol, PERIOD_CURRENT, cfg.atr_period);
      if(m_hBands == INVALID_HANDLE || m_hAdx == INVALID_HANDLE) return false;
      return true;
   }

   void Deinit()
   {
      if(m_hBands != INVALID_HANDLE) IndicatorRelease(m_hBands);
      if(m_hAdx != INVALID_HANDLE) IndicatorRelease(m_hAdx);
      m_hBands = INVALID_HANDLE;
      m_hAdx = INVALID_HANDLE;
   }

   bool IsActive(const string symbol, const SConfig &cfg)
   {
      if(m_symbol != symbol) return false;
      LoadBands();

      double adxBuf[];
      ArraySetAsSeries(adxBuf, true);
      if(CopyBuffer(m_hAdx, 0, 0, 1, adxBuf) >= 1) m_lastAdx = adxBuf[0];

      double price = SymbolInfoDouble(symbol, SYMBOL_BID);
      if(price <= 0.0 || m_lastWidth <= 0.0) return false;

      double medianW = MedianWidth(50);
      bool compressed = (medianW > 0.0 && m_lastWidth <= medianW * 1.1);
      bool adxWeak = (m_lastAdx < cfg.adx_threshold);
      bool inside = (price <= m_lastUpper && price >= m_lastLower);

      m_lastEdge = Edge(symbol, cfg);
      return adxWeak && compressed && inside;
   }

   double Edge(const string symbol, const SConfig &cfg)
   {
      if(m_symbol != symbol) return 0.0;
      if(m_lastUpper <= 0.0 || m_lastLower <= 0.0) LoadBands();
      if(m_lastWidth <= 0.0) return 0.0;
      double price = SymbolInfoDouble(symbol, SYMBOL_BID);
      if(price <= 0.0) return 0.0;
      double e = (price - m_lastMiddle) / (m_lastWidth / 2.0);
      if(e > 1.0) e = 1.0;
      if(e < -1.0) e = -1.0;
      m_lastEdge = e;
      return e;
   }

   double LastUpper()  const { return m_lastUpper; }
   double LastLower()  const { return m_lastLower; }
   double LastMiddle() const { return m_lastMiddle; }
   double LastWidth()  const { return m_lastWidth; }
   double LastEdge()   const { return m_lastEdge; }
   double LastAdx()    const { return m_lastAdx; }
};

#endif