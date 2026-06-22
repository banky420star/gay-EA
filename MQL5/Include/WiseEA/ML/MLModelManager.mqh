#ifndef WISEEA_MLMODELMANAGER_MQH
#define WISEEA_MLMODELMANAGER_MQH

#include "../Core/Types.mqh"
#include "../Core/Utils.mqh"
#include "../Core/ScoreMath.mqh"
#include "MLTypes.mqh"

class CMLModelManager
{
private:
   bool                 m_dummy_mode;
   bool                 m_loaded;
   ModelMetadata        m_meta_encoder;
   ModelMetadata        m_meta_director;
   ModelMetadata        m_meta_critic;

public:
   CMLModelManager()
   {
      m_dummy_mode = true;
      m_loaded = false;
      ZeroMemory(m_meta_encoder);
      ZeroMemory(m_meta_director);
      ZeroMemory(m_meta_critic);
   }

   bool Init(bool dummy_mode = true)
   {
      m_dummy_mode = dummy_mode;
      m_loaded = false;
      if(m_dummy_mode)
      {
         m_loaded = true;
         return true;
      }
      m_loaded = LoadModels();
      return m_loaded;
   }

   bool LoadModels()
   {
      if(m_dummy_mode)
         return true;
      // Phase 2: load Files/WiseEA/models/model_encoder.nnw,
      // model_director.nnw, model_critic.nnw via a NeuroNet wrapper.
      // Until the wrapper exists, article mode cannot serve predictions.
      m_loaded = false;
      return false;
   }

   MLDecision Predict(TradeCandidate &candidate, double &features[],
                      AccountSnapshot &account, StrategyHealth &health)
   {
      if(m_dummy_mode)
         return DummyPredict(candidate, features, account, health);
      return ArticleModelPredict(candidate, features, account, health);
   }

private:
   MLDecision DummyPredict(TradeCandidate &candidate, double &features[],
                           AccountSnapshot &account, StrategyHealth &health)
   {
      MLDecision ml;
      ZeroMemory(ml);
      ml.available = true;

      ml.regime_trend_prob     = 0.60;
      ml.regime_range_prob     = 0.20;
      ml.regime_breakout_prob  = 0.10;
      ml.regime_reversal_prob  = 0.10;
      ml.unsafe_prob           = 0.05;

      ml.director_score = Clamp(candidate.raw_score, 0.0, 100.0);
      ml.critic_score   = 70.0;
      ml.expected_r     = 0.30;
      ml.confidence     = 0.70;
      ml.risk_multiplier = 1.0;

      if(account.drawdown_pct > 5.0)
      {
         ml.action = ACTION_BLOCK;
         ml.risk_multiplier = 0.0;
         ml.reason = "drawdown_too_high";
         return ml;
      }
      if(health.expectancy_20 < -0.10 && health.trades_20 >= 20)
      {
         ml.action = ACTION_REDUCE_RISK;
         ml.risk_multiplier = 0.25;
         ml.reason = "strategy_expectancy_weak";
         return ml;
      }
      if(candidate.raw_score >= 75.0)
      {
         ml.action = ACTION_TRADE;
         ml.risk_multiplier = 0.75;
         ml.reason = "dummy_ml_approved";
         return ml;
      }
      ml.action = ACTION_BLOCK;
      ml.risk_multiplier = 0.0;
      ml.reason = "score_too_low";
      return ml;
   }

   MLDecision ArticleModelPredict(TradeCandidate &candidate, double &features[],
                                  AccountSnapshot &account, StrategyHealth &health)
   {
      // Phase 2 plan:
      //   1) encoder.forward(features) -> regime vector (5 probs)
      //   2) director.forward(features, regime) -> director_score
      //   3) critic.forward(features, regime, candidate) -> critic_score, expected_r
      //   4) map regime probs into MLDecision fields
      //   5) apply same decision logic as DummyPredict (drawdown/expectancy/score)
      MLDecision ml;
      ZeroMemory(ml);
      ml.available = false;
      ml.action = ACTION_BLOCK;
      ml.risk_multiplier = 0.0;
      ml.reason = "article_model_predict_not_implemented_yet";
      return ml;
   }
};

#endif