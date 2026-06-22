#ifndef WISEEA_SCOREMATH_MQH
#define WISEEA_SCOREMATH_MQH

#include "Types.mqh"
#include "Config.mqh"

double Clamp(double v, double lo, double hi)
{
   if(v < lo) return lo;
   if(v > hi) return hi;
   return v;
}

double CombineScores(const ScoreBreakdown &s, const SConfig &c)
{
   double wsum = c.signal_w + c.regime_w + c.health_w + c.exec_w + c.risk_w;
   if(wsum <= 0.0) return 0.0;
   double finalScore = (s.signal * c.signal_w
                 + s.regime_fit * c.regime_w
                 + s.strategy_health * c.health_w
                 + s.execution * c.exec_w
                 + s.risk_state * c.risk_w) / wsum;
   return Clamp(finalScore, 0.0, 100.0);
}

ENUM_EXEC_MODE ScoreToMode(double finalScore, const SConfig &c)
{
   if(finalScore >= c.full_risk_threshold) return MODE_LIVE;
   if(finalScore >= c.normal_threshold)    return MODE_LIVE;
   if(finalScore >= c.reduced_threshold)   return MODE_REDUCED;
   if(finalScore >= c.watch_threshold)     return MODE_SAFE;
   return MODE_PAUSED;
}

double PctRank(double value, double &series[], int count)
{
   if(count <= 0) return 50.0;
   int below = 0;
   int equal = 0;
   for(int i = 0; i < count; i++)
   {
      if(series[i] < value) below++;
      else if(series[i] == value) equal++;
   }
   double rank = (double)below + 0.5 * (double)equal;
   return 100.0 * rank / (double)count;
}

#endif