#ifndef WISEEA_ISTRATEGY_MQH
#define WISEEA_ISTRATEGY_MQH

#include "../Core/Types.mqh"
#include "../Core/Config.mqh"

class IStrategy
{
public:
   virtual bool              Init(string symbol, const SConfig &cfg) = 0;
   virtual void              Deinit() = 0;
   virtual string            Id() = 0;
   virtual ENUM_MARKET_STATE PreferredState() = 0;
   virtual TradeCandidate    Evaluate(const string symbol, const ENUM_MARKET_STATE state, const SConfig &cfg) = 0;
   virtual bool              CanTradeNow(const ENUM_MARKET_STATE state, const SConfig &cfg) = 0;
};

void EmptyCandidate(TradeCandidate &c)
{
   c.strategy_id = "";
   c.symbol      = "";
   c.direction   = 0;
   c.entry       = 0.0;
   c.sl          = 0.0;
   c.tp          = 0.0;
   c.rr          = 0.0;
   c.raw_score   = 0.0;
   c.reason      = "";
   c.time        = 0;
}

#endif