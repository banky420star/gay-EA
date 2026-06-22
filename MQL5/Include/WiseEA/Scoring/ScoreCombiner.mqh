#ifndef WISEEA_SCORING_SCORECOMBINER_MQH
#define WISEEA_SCORING_SCORECOMBINER_MQH

#include "../Core/Types.mqh"
#include "../Core/Config.mqh"
#include "../Core/ScoreMath.mqh"
#include "../Core/Logger.mqh"
#include "../ML/CriticScorer.mqh"

class CScoreCombiner
{
private:
   CCriticScorer  m_critic;
   CLogger*       m_log;

public:
   CScoreCombiner()
   {
      m_log = CLogger::Instance();
   }

   double Combine(const ScoreBreakdown &classic, const MLDecision &ml, const SConfig &cfg)
   {
      double classic_final = CombineScores(classic, cfg);

      double signal_score   = classic.signal;
      double health_score   = classic.strategy_health;
      double execution      = classic.execution;
      double risk_state     = classic.risk_state;
      double ml_final_equivalent = m_critic.CombineFinalScore(signal_score,
                                                             ml.director_score,
                                                             ml.critic_score,
                                                             health_score,
                                                             execution,
                                                             risk_state);

      double combined = 0.5 * classic_final + 0.5 * ml_final_equivalent;
      return Clamp(combined, 0.0, 100.0);
   }

   string Explain(const ScoreBreakdown &classic, const MLDecision &ml, const SConfig &cfg)
   {
      double classic_final = CombineScores(classic, cfg);
      double ml_final_equivalent = m_critic.CombineFinalScore(classic.signal,
                                                             ml.director_score,
                                                             ml.critic_score,
                                                             classic.strategy_health,
                                                             classic.execution,
                                                             classic.risk_state);
      double combined = 0.5 * classic_final + 0.5 * ml_final_equivalent;
      ENUM_EXEC_MODE mode = ModeFromCombined(combined, cfg);

      return "classic=" + DoubleToString(classic_final, 1)
           + " ml_eq=" + DoubleToString(ml_final_equivalent, 1)
           + " dir=" + DoubleToString(ml.director_score, 1)
           + " crit=" + DoubleToString(ml.critic_score, 1)
           + " combined=" + DoubleToString(combined, 1)
           + " mode=" + ModeStr(mode);
   }

   ENUM_EXEC_MODE ModeFromCombined(double combined, const SConfig &cfg)
   {
      return ScoreToMode(combined, cfg);
   }

private:
   string ModeStr(const ENUM_EXEC_MODE m) const
   {
      switch(m)
      {
         case MODE_LIVE:    return "LIVE";
         case MODE_REDUCED: return "REDUCED";
         case MODE_SAFE:    return "SAFE";
         case MODE_PAUSED:  return "PAUSED";
      }
      return "?";
   }
};

#endif