#ifndef WISEEA_DIRECTORGATE_MQH
#define WISEEA_DIRECTORGATE_MQH

#include "../Core/Types.mqh"
#include "MLTypes.mqh"

class CDirectorGate
{
public:
   bool Approve(TradeCandidate &candidate, MLDecision &ml, string &block_reason)
   {
      block_reason = "";
      if(!ml.available)
      {
         block_reason = "ml_unavailable";
         return false;
      }
      if(ml.action == ACTION_SAFE_MODE)
      {
         block_reason = "safe_mode";
         return false;
      }
      if(ml.action == ACTION_BLOCK)
      {
         block_reason = ml.reason;
         if(StringLen(block_reason) == 0)
            block_reason = "ml_blocked";
         return false;
      }
      if(ml.unsafe_prob > 0.35)
      {
         block_reason = "unsafe_market_probability_high";
         return false;
      }
      if(ml.director_score < 65.0)
      {
         block_reason = "director_score_too_low";
         return false;
      }
      if(ml.critic_score < 55.0)
      {
         block_reason = "critic_score_too_low";
         return false;
      }
      return true;
   }
};

#endif