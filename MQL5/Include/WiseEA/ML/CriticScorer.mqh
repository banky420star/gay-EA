#ifndef WISEEA_ML_CRITICSCORER_MQH
#define WISEEA_ML_CRITICSCORER_MQH

#include "../Core/Types.mqh"
#include "../Core/Logger.mqh"

class CCriticScorer
{
private:
   CLogger* m_log;

   double Clamp(double v, double minv, double maxv)
   {
      if(v < minv) return minv;
      if(v > maxv) return maxv;
      return v;
   }

   double HealthScore(const StrategyHealth &health)
   {
      double score = 50.0;
      if(health.trades_20 >= 20)
      {
         score = 50.0
               + health.expectancy_20 * 100.0
               + (health.profit_factor_20 - 1.0) * 20.0
               - health.drawdown_20 * 5.0;
      }
      return Clamp(score, 0.0, 100.0);
   }

   double CombineCore(double signal_score, double director, double critic,
                     double health_score, double execution_score, double risk_score)
   {
      double finalScore = signal_score  * 0.25
                   + director      * 0.25
                   + critic        * 0.25
                   + health_score  * 0.10
                   + execution_score * 0.10
                   + risk_score    * 0.05;
      return Clamp(finalScore, 0.0, 100.0);
   }

public:
   CCriticScorer()
   {
      m_log = CLogger::Instance();
   }

   double CombineFinalScore(TradeCandidate &candidate, MLDecision &ml,
                            StrategyHealth &health, double execution_score, double risk_score)
   {
      double signal_score = candidate.raw_score;
      double director     = ml.director_score;
      double critic       = ml.critic_score;
      double health_score = HealthScore(health);
      return CombineCore(signal_score, director, critic, health_score,
                         execution_score, risk_score);
   }

   double CombineFinalScore(double signal_score, double director, double critic,
                            double health_score, double execution_score, double risk_score)
   {
      return CombineCore(signal_score, director, critic, health_score,
                         execution_score, risk_score);
   }
};

#endif