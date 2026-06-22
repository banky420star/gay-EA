#ifndef WISEEA_VWAPDISTANCE_MQH
#define WISEEA_VWAPDISTANCE_MQH

#include "IIndicatorSignal.mqh"
#include "../Core/Logger.mqh"

class CVWAPDistance : public IIndicatorSignal
{
private:
   string m_symbol;
   int    m_atr_handle;
   int    m_atr_period;
   int    m_session_start_hour;
   int    m_session_end_hour;
   bool   m_use_session_filter;
   double m_band_atr;
   double m_last_value;
   int    m_last_dir;

   datetime SessionStart(datetime t)
   {
      MqlDateTime d;
      TimeToStruct(t, d);
      d.hour = m_session_start_hour;
      d.min = 0;
      d.sec = 0;
      return StructToTime(d);
   }

public:
   CVWAPDistance()
   {
      m_symbol = "";
      m_atr_handle = INVALID_HANDLE;
      m_atr_period = 14;
      m_session_start_hour = 7;
      m_session_end_hour = 20;
      m_use_session_filter = true;
      m_band_atr = 0.25;
      m_last_value = 0.5;
      m_last_dir = 0;
   }

   ~CVWAPDistance() { Deinit(); }

   virtual bool Init(string symbol, const SConfig &cfg)
   {
      m_symbol = symbol;
      m_atr_period = cfg.atr_period;
      m_session_start_hour = cfg.session_start_hour;
      m_session_end_hour = cfg.session_end_hour;
      m_use_session_filter = cfg.use_session_filter;
      m_atr_handle = iATR(symbol, PERIOD_CURRENT, m_atr_period);
      if(m_atr_handle == INVALID_HANDLE)
      {
         CLogger::Instance().Error("VWAPDistance init failed: ATR handle");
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

   virtual string Name() { return "VWAPDistance"; }
   virtual bool NonRepainting() { return true; }

   virtual double Value()
   {
      m_last_value = 0.5;
      m_last_dir = 0;

      datetime now = TimeCurrent();
      datetime start = SessionStart(now);
      if(now < start) start -= 86400;

      double atr[];
      ArraySetAsSeries(atr, true);
      if(CopyBuffer(m_atr_handle, 0, 0, 2, atr) <= 0) return 0.5;
      double a = atr[0];
      if(a <= 0.0) return 0.5;

      MqlRates rates[];
      ArraySetAsSeries(rates, true);
      int copied = CopyRates(m_symbol, PERIOD_M1, start, now, rates);
      if(copied <= 0) return 0.5;

      double pv = 0.0;
      double vol = 0.0;
      for(int i = 0; i < copied; i++)
      {
         double tp = (rates[i].high + rates[i].low + rates[i].close) / 3.0;
         double v = (double)rates[i].tick_volume;
         if(v <= 0.0) v = 1.0;
         pv += tp * v;
         vol += v;
      }
      if(vol <= 0.0) return 0.5;
      double vwap = pv / vol;

      double price = SymbolInfoDouble(m_symbol, SYMBOL_BID);
      if(price <= 0.0)
      {
         double cl[];
         ArraySetAsSeries(cl, true);
         if(CopyClose(m_symbol, PERIOD_CURRENT, 0, 1, cl) <= 0) return 0.5;
         price = cl[0];
      }

      double dist = (price - vwap) / a;
      double strength = MathMin(1.0, MathAbs(dist));
      if(dist > 0.0)
      {
         m_last_dir = 1;
         m_last_value = 0.5 + 0.5 * strength;
      }
      else
      {
         m_last_dir = -1;
         m_last_value = 0.5 - 0.5 * strength;
      }
      return m_last_value;
   }

   virtual bool IsBuy()  { if(m_last_value == 0.5 && m_last_dir == 0) Value(); double band = m_band_atr; return (m_last_dir == 1 && (m_last_value - 0.5) * 2.0 >= band); }
   virtual bool IsSell() { if(m_last_value == 0.5 && m_last_dir == 0) Value(); double band = m_band_atr; return (m_last_dir == -1 && (0.5 - m_last_value) * 2.0 >= band); }
};

#endif