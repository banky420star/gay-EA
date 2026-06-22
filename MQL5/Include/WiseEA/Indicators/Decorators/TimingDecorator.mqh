#ifndef WISEEA_TIMINGDECORATOR_MQH
#define WISEEA_TIMINGDECORATOR_MQH

#include "BaseDecorator.mqh"
#include "../../Core/Logger.mqh"

class CTimingDecorator : public CBaseDecorator
{
private:
   double m_warn_us;

public:
   CTimingDecorator(IIndicatorSignal* inner, double warn_microseconds = 500.0)
      : CBaseDecorator(inner)
   {
      m_warn_us = warn_microseconds;
   }

   virtual double Value()
   {
      ulong t0 = GetMicrosecondCount();
      double v = m_inner.Value();
      ulong t1 = GetMicrosecondCount();
      double elapsed = (double)(t1 - t0);
      string src = m_inner.Name() + "+timing";
      if(elapsed > m_warn_us)
         CLogger::Instance().Warn(src + " Value us=" + DoubleToString(elapsed, 1) + " > " + DoubleToString(m_warn_us, 1));
      else
         CLogger::Instance().Debug(src + " Value us=" + DoubleToString(elapsed, 1));
      return v;
   }
};

#endif