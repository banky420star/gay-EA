#ifndef WISEEA_REWARDENGINE_MQH
#define WISEEA_REWARDENGINE_MQH

#include "../Core/Types.mqh"
#include "../Core/ScoreMath.mqh"
#include "MLTypes.mqh"

class CRewardEngine
{
public:
   // Scan forward bars from entry. If TP is touched first -> +1, if SL first -> -1.
   // If neither is hit within bars_forward, return a soft reward in [-1,1]
   // based on max favorable vs max adverse excursion normalized by risk.
   double CalculateReward(double entry, double sl, double tp,
                          ENUM_WISE_DIRECTION direction, int bars_forward)
   {
      double risk = entry - sl;
      if(risk < 0.0) risk = -risk;
      if(risk <= 0.0)
         return 0.0;

      string symbol = _Symbol;
      double max_favorable = 0.0;
      double max_adverse = 0.0;

      if(direction == WISE_BUY)
      {
         for(int i = 1; i <= bars_forward; i++)
         {
            double high = iHigh(symbol, _Period, i);
            double low  = iLow(symbol,  _Period, i);
            if(high <= 0.0 || low <= 0.0) continue;

            double fav = high - entry;
            double adv = entry - low;
            if(fav > max_favorable) max_favorable = fav;
            if(adv > max_adverse)   max_adverse   = adv;

            if(high >= tp) return 1.0;
            if(low  <= sl) return -1.0;
         }
      }
      else if(direction == WISE_SELL)
      {
         for(int i = 1; i <= bars_forward; i++)
         {
            double high = iHigh(symbol, _Period, i);
            double low  = iLow(symbol,  _Period, i);
            if(high <= 0.0 || low <= 0.0) continue;

            double fav = entry - low;
            double adv = high - entry;
            if(fav > max_favorable) max_favorable = fav;
            if(adv > max_adverse)   max_adverse   = adv;

            if(low  <= tp) return 1.0;
            if(high >= sl) return -1.0;
         }
      }
      else
      {
         return 0.0;
      }

      double soft_reward = (max_favorable - max_adverse) / risk;
      return Clamp(soft_reward, -1.0, 1.0);
   }
};

#endif