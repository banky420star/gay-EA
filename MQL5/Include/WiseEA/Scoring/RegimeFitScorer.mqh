#ifndef WISEEA_REGIMEFITSCORER_MQH
#define WISEEA_REGIMEFITSCORER_MQH

#include "../Core/Types.mqh"
#include "../Core/Config.mqh"

class CRegimeFitScorer
{
public:
   double Fit(const string strategy_id, const ENUM_MARKET_STATE state, const SConfig &cfg)
   {
      ENUM_MARKET_STATE preferred = PreferredState(strategy_id);
      if(preferred == state)
         return 100.0;
      if(IsAdjacent(preferred, state))
         return 60.0;
      return 0.0;
   }

   string FitReason(const string strategy_id, const ENUM_MARKET_STATE state, const SConfig &cfg)
   {
      ENUM_MARKET_STATE preferred = PreferredState(strategy_id);
      double v = Fit(strategy_id, state, cfg);
      return "regime " + StateName(state) + " vs pref " + StateName(preferred)
           + " -> " + DoubleToString(v, 1);
   }

   static ENUM_MARKET_STATE PreferredState(const string strategy_id)
   {
      if(strategy_id == STRAT_TREND_PULLBACK)      return STATE_TREND;
      if(strategy_id == STRAT_BREAKOUT_EXPANSION)  return STATE_BREAKOUT_EXPANSION;
      if(strategy_id == STRAT_RANGE_REVERSION)     return STATE_RANGE;
      if(strategy_id == STRAT_DIVERGENCE_REVERSAL) return STATE_REVERSAL_ZONE;
      if(strategy_id == STRAT_VOL_PROTECTION)      return STATE_UNSAFE_VOLATILITY;
      return STATE_TREND;
   }

   static string StateName(const ENUM_MARKET_STATE s)
   {
      switch(s)
      {
         case STATE_TREND:               return "TREND";
         case STATE_RANGE:               return "RANGE";
         case STATE_BREAKOUT_EXPANSION:  return "BREAKOUT";
         case STATE_REVERSAL_ZONE:       return "REVERSAL";
         case STATE_DEAD_MARKET:         return "DEAD";
         case STATE_UNSAFE_VOLATILITY:   return "UNSAFE_VOL";
      }
      return "?";
   }

private:
   static bool IsAdjacent(const ENUM_MARKET_STATE preferred, const ENUM_MARKET_STATE state)
   {
      switch(preferred)
      {
         case STATE_TREND:
            return (state == STATE_BREAKOUT_EXPANSION);

         case STATE_BREAKOUT_EXPANSION:
            return (state == STATE_TREND) || (state == STATE_UNSAFE_VOLATILITY);

         case STATE_RANGE:
            return (state == STATE_DEAD_MARKET);

         case STATE_REVERSAL_ZONE:
            return (state == STATE_RANGE) || (state == STATE_TREND);

         case STATE_DEAD_MARKET:
            return (state == STATE_RANGE);

         case STATE_UNSAFE_VOLATILITY:
            return (state == STATE_BREAKOUT_EXPANSION);
      }
      return false;
   }
};

#endif