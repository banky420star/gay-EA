#ifndef WISEEA_ATRSTATE_MQH
#define WISEEA_ATRSTATE_MQH

#include "IIndicatorSignal.mqh"
#include "../Core/Logger.mqh"

class CATRState : public IIndicatorSignal
{
private:
   string m_symbol;
   int    m_atr_handle;
   int    m_atr_period;
   int    m_lookback;

public:
   CATRState()
   {
      m_symbol = "";
      m_atr_handle = INVALID_HANDLE;
      m_atr_period = 14;
      m_lookback = 200;
   }

   ~CATRState() { Deinit(); }

   virtual bool Init(string symbol, const SConfig &cfg)
   {
      m_symbol = symbol;
      m_atr_period = cfg.atr_period;
      m_atr_handle = iATR(symbol, PERIOD_CURRENT, m_atr_period);
      if(m_atr_handle == INVALID_HANDLE)
      {
         CLogger::Instance().Error("ATRState init failed: ATR handle");
         return false;
      }
      return true;
   }

   virtual void Deinit()
   {
      if(m_atr_handle != INVALID_HANDLE)
      {
         IndicatorRelease(m_atr_handle);
         m_atr_handle = INVALID_HANDLE;
      }
   }

   virtual string Name() { return "ATRState"; }
   virtual bool NonRepainting() { return true; }

   virtual double Value()
   {
      int n = m_lookback;
      double buf[];
      ArraySetAsSeries(buf, true);
      if(CopyBuffer(m_atr_handle, 0, 0, n, buf) <= 0) return 0.5;
      int size = ArraySize(buf);
      if(size < 2) return 0.5;
      double cur = buf[0];
      int less = 0;
      for(int i = 1; i < size; i++)
         if(buf[i] < cur) less++;
      double pct = (double)less / (double)(size - 1);
      return pct;
   }

   virtual bool IsBuy()  { return (Value() >= 0.80); }
   virtual bool IsSell() { return (Value() <= 0.20); }
};

#endif