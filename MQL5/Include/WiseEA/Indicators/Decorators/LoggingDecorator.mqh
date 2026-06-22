#ifndef WISEEA_LOGGINGDECORATOR_MQH
#define WISEEA_LOGGINGDECORATOR_MQH

#include "BaseDecorator.mqh"
#include "../../Core/Logger.mqh"

class CLoggingDecorator : public CBaseDecorator
{
public:
   CLoggingDecorator(IIndicatorSignal* inner) : CBaseDecorator(inner) {}

   virtual double Value()
   {
      double v = m_inner.Value();
      CLogger::Instance().Info(m_inner.Name() + "+log Value=" + DoubleToString(v, 4));
      return v;
   }

   virtual bool IsBuy()
   {
      bool b = m_inner.IsBuy();
      CLogger::Instance().Info(m_inner.Name() + "+log IsBuy=" + (string)b);
      return b;
   }

   virtual bool IsSell()
   {
      bool b = m_inner.IsSell();
      CLogger::Instance().Info(m_inner.Name() + "+log IsSell=" + (string)b);
      return b;
   }
};

#endif