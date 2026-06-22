#ifndef WISEEA_EMASLOPESIGNAL_MQH
#define WISEEA_EMASLOPESIGNAL_MQH

#include "IIndicatorSignal.mqh"
#include "../Core/Logger.mqh"

class CEMASlopeSignal : public IIndicatorSignal
{
private:
   string m_symbol;
   int    m_ema_handle;
   int    m_atr_handle;
   int    m_ema_period;
   int    m_atr_period;
   int    m_slope_bars;
   double m_min_slope_atr;
   double m_last_value;
   int    m_last_dir;

public:
   CEMASlopeSignal()
   {
      m_symbol = "";
      m_ema_handle = INVALID_HANDLE;
      m_atr_handle = INVALID_HANDLE;
      m_ema_period = 20;
      m_atr_period = 14;
      m_slope_bars = 5;
      m_min_slope_atr = 0.10;
      m_last_value = 0.5;
      m_last_dir = 0;
   }

   ~CEMASlopeSignal() { Deinit(); }

   virtual bool Init(string symbol, const SConfig &cfg)
   {
      m_symbol = symbol;
      m_ema_period = cfg.ema_fast;
      m_atr_period = cfg.atr_period;
      m_ema_handle = iMA(symbol, PERIOD_CURRENT, m_ema_period, 0, MODE_EMA, PRICE_CLOSE);
      m_atr_handle = iATR(symbol, PERIOD_CURRENT, m_atr_period);
      if(m_ema_handle == INVALID_HANDLE || m_atr_handle == INVALID_HANDLE)
      {
         CLogger::Instance().Error("EMASlope init failed: handles");
         return false;
      }
      return true;
   }

   virtual void Deinit()
   {
      if(m_ema_handle != INVALID_HANDLE) { IndicatorRelease(m_ema_handle); m_ema_handle = INVALID_HANDLE; }
      if(m_atr_handle != INVALID_HANDLE) { IndicatorRelease(m_atr_handle); m_atr_handle = INVALID_HANDLE; }
   }

   virtual string Name() { return "EMASlope"; }
   virtual bool NonRepainting() { return true; }

   virtual double Value()
   {
      m_last_value = 0.5;
      m_last_dir = 0;

      int need = m_slope_bars + 5;
      double ema[], atr[];
      ArraySetAsSeries(ema, true);
      ArraySetAsSeries(atr, true);
      if(CopyBuffer(m_ema_handle, 0, 0, need, ema) <= 0) return 0.5;
      if(CopyBuffer(m_atr_handle, 0, 0, need, atr) <= 0) return 0.5;
      if(ArraySize(ema) < m_slope_bars + 1 || ArraySize(atr) < 1) return 0.5;

      double slope = ema[0] - ema[m_slope_bars];
      double a = atr[0];
      if(a <= 0.0) return 0.5;

      double norm = slope / a;
      double mag = MathAbs(norm);
      double strength = MathMin(1.0, mag / 1.0);

      if(norm > 0.0)
      {
         m_last_dir = 1;
         m_last_value = 0.5 + 0.5 * strength;
      }
      else if(norm < 0.0)
      {
         m_last_dir = -1;
         m_last_value = 0.5 - 0.5 * strength;
      }
      return m_last_value;
   }

   virtual bool IsBuy()  { if(m_last_value == 0.5 && m_last_dir == 0) Value(); return (m_last_dir == 1 && MathAbs(m_last_value - 0.5) * 2.0 >= m_min_slope_atr); }
   virtual bool IsSell() { if(m_last_value == 0.5 && m_last_dir == 0) Value(); return (m_last_dir == -1 && MathAbs(m_last_value - 0.5) * 2.0 >= m_min_slope_atr); }
};

#endif