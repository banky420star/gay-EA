#ifndef WISEEA_BASEDECORATOR_MQH
#define WISEEA_BASEDECORATOR_MQH

#include "../IIndicatorSignal.mqh"

class CBaseDecorator : public IIndicatorSignal
{
protected:
   IIndicatorSignal* m_inner;

public:
   CBaseDecorator(IIndicatorSignal* inner)
   {
      m_inner = inner;
   }

   ~CBaseDecorator()
   {
      if(CheckPointer(m_inner) == POINTER_DYNAMIC)
         delete m_inner;
   }

   virtual bool   Init(string symbol, const SConfig &cfg) { return m_inner.Init(symbol, cfg); }
   virtual void   Deinit()                                 { m_inner.Deinit(); }
   virtual double Value()                                  { return m_inner.Value(); }
   virtual bool   IsBuy()                                  { return m_inner.IsBuy(); }
   virtual bool   IsSell()                                 { return m_inner.IsSell(); }
   virtual string Name()                                   { return m_inner.Name(); }
   virtual bool   NonRepainting()                          { return m_inner.NonRepainting(); }
};

#endif