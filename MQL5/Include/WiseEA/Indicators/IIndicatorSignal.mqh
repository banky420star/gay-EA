#ifndef WISEEA_IINDICATORSIGNAL_MQH
#define WISEEA_IINDICATORSIGNAL_MQH

#include "../Core/Types.mqh"
#include "../Core/Config.mqh"

class IIndicatorSignal
{
public:
   virtual bool   Init(string symbol, const SConfig &cfg) = 0;
   virtual void   Deinit() = 0;
   virtual double Value() = 0;
   virtual bool   IsBuy()  = 0;
   virtual bool   IsSell() = 0;
   virtual string Name()   = 0;
   virtual bool   NonRepainting() = 0;
};

#endif