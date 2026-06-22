#ifndef WISEEA_TRENDSTATE_MQH
#define WISEEA_TRENDSTATE_MQH

#include <WiseEA/Core/Types.mqh>
#include <WiseEA/Core/Config.mqh>

class CTrendState
{
private:
   string m_symbol;
   int    m_hMaFast;
   int    m_hMaSlow;
   int    m_hAdx;
   int    m_hAtr;
   double m_lastStrength;
   double m_lastSlopeFast;
   double m_lastSlopeSlow;
   double m_lastAdx;
   double m_lastAtr;

   double Slope(int handle, int bars)
   {
      if(handle == INVALID_HANDLE) return 0.0;
      double buf[];
      ArraySetAsSeries(buf, true);
      if(CopyBuffer(handle, 0, 0, bars + 1, buf) < bars + 1) return 0.0;
      return buf[0] - buf[bars];
   }

   double AtrStability(int atrHandle, int lookback)
   {
      if(atrHandle == INVALID_HANDLE) return 0.0;
      double buf[];
      ArraySetAsSeries(buf, true);
      if(CopyBuffer(atrHandle, 0, 0, lookback, buf) < lookback) return 0.0;
      double mean = 0.0;
      for(int i = 0; i < lookback; i++) mean += buf[i];
      mean /= lookback;
      if(mean <= 0.0) return 0.0;
      double dev = 0.0;
      for(int i = 0; i < lookback; i++)
      {
         double d = buf[i] - mean;
         dev += MathAbs(d);
      }
      dev /= lookback;
      double cv = dev / mean;
      double stab = 1.0 - MathMin(cv, 1.0);
      return stab;
   }

public:
   CTrendState()
   {
      m_symbol = "";
      m_hMaFast = INVALID_HANDLE;
      m_hMaSlow = INVALID_HANDLE;
      m_hAdx = INVALID_HANDLE;
      m_hAtr = INVALID_HANDLE;
      m_lastStrength = 0.0;
      m_lastSlopeFast = 0.0;
      m_lastSlopeSlow = 0.0;
      m_lastAdx = 0.0;
      m_lastAtr = 0.0;
   }

   bool Init(const string symbol, const SConfig &cfg)
   {
      m_symbol = symbol;
      m_hMaFast = iMA(symbol, PERIOD_CURRENT, cfg.ema_fast, 0, MODE_EMA, PRICE_CLOSE);
      m_hMaSlow = iMA(symbol, PERIOD_CURRENT, cfg.ema_slow, 0, MODE_EMA, PRICE_CLOSE);
      m_hAdx = iADX(symbol, PERIOD_CURRENT, cfg.atr_period);
      m_hAtr = iATR(symbol, PERIOD_CURRENT, cfg.atr_period);
      if(m_hMaFast == INVALID_HANDLE || m_hMaSlow == INVALID_HANDLE ||
         m_hAdx == INVALID_HANDLE || m_hAtr == INVALID_HANDLE)
         return false;
      return true;
   }

   void Deinit()
   {
      if(m_hMaFast != INVALID_HANDLE) IndicatorRelease(m_hMaFast);
      if(m_hMaSlow != INVALID_HANDLE) IndicatorRelease(m_hMaSlow);
      if(m_hAdx != INVALID_HANDLE) IndicatorRelease(m_hAdx);
      if(m_hAtr != INVALID_HANDLE) IndicatorRelease(m_hAtr);
      m_hMaFast = INVALID_HANDLE;
      m_hMaSlow = INVALID_HANDLE;
      m_hAdx = INVALID_HANDLE;
      m_hAtr = INVALID_HANDLE;
   }

   bool IsActive(const string symbol, const SConfig &cfg)
   {
      if(m_symbol != symbol) return false;
      double strength = Strength(symbol, cfg);
      return strength >= 0.5 && m_lastAdx >= cfg.adx_threshold;
   }

   double Strength(const string symbol, const SConfig &cfg)
   {
      if(m_symbol != symbol) return 0.0;
      m_lastSlopeFast = Slope(m_hMaFast, 5);
      m_lastSlopeSlow = Slope(m_hMaSlow, 5);

      double adxBuf[];
      ArraySetAsSeries(adxBuf, true);
      if(CopyBuffer(m_hAdx, 0, 0, 1, adxBuf) >= 1) m_lastAdx = adxBuf[0];

      double atrBuf[];
      ArraySetAsSeries(atrBuf, true);
      if(CopyBuffer(m_hAtr, 0, 0, 1, atrBuf) >= 1) m_lastAtr = atrBuf[0];

      double stab = AtrStability(m_hAtr, 20);

      double point = SymbolInfoDouble(symbol, SYMBOL_POINT);
      if(point <= 0.0) point = 0.00001;

      double slopeMag = (MathAbs(m_lastSlopeFast) + MathAbs(m_lastSlopeSlow)) / (2.0 * point);
      double slopeScore = MathMin(slopeMag / 50.0, 1.0);

      double adxScore = 0.0;
      if(m_lastAdx >= cfg.adx_threshold)
         adxScore = MathMin((m_lastAdx - cfg.adx_threshold) / 25.0 + 0.5, 1.0);
      else
         adxScore = MathMax(m_lastAdx / cfg.adx_threshold, 0.0) * 0.5;

      bool aligned = (m_lastSlopeFast * m_lastSlopeSlow > 0.0);
      double alignMul = aligned ? 1.0 : 0.4;

      m_lastStrength = MathMin((slopeScore * 0.4 + adxScore * 0.4 + stab * 0.2) * alignMul, 1.0);
      return m_lastStrength;
   }

   double LastAdx()       const { return m_lastAdx; }
   double LastAtr()       const { return m_lastAtr; }
   double LastSlopeFast() const { return m_lastSlopeFast; }
   double LastSlopeSlow() const { return m_lastSlopeSlow; }
   double LastStrength()  const { return m_lastStrength; }
};

#endif