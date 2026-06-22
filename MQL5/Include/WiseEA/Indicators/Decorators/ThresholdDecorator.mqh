#ifndef WISEEA_THRESHOLDDECORATOR_MQH
#define WISEEA_THRESHOLDDECORATOR_MQH

#include "BaseDecorator.mqh"

class CThresholdDecorator : public CBaseDecorator
{
private:
   double m_lo;
   double m_hi;

public:
   CThresholdDecorator(IIndicatorSignal* inner, double lo, double hi) : CBaseDecorator(inner)
   {
      m_lo = lo;
      m_hi = hi;
   }

   virtual bool IsBuy()
   {
      if(!m_inner.NonRepainting()) return m_inner.IsBuy();
      return (m_inner.Value() >= m_hi);
   }

   virtual bool IsSell()
   {
      if(!m_inner.NonRepainting()) return m_inner.IsSell();
      return (m_inner.Value() <= m_lo);
   }
};

#endif