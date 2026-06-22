#ifndef WISEEA_ML_LSTMREGIMEENCODER_MQH
#define WISEEA_ML_LSTMREGIMEENCODER_MQH

#include "../Core/Types.mqh"
#include "../Core/Logger.mqh"

#ifndef WISE_NUM_REGIMES
#define WISE_NUM_REGIMES 5
#endif

#ifndef WISE_ENCODER_LATENT_DIM
#define WISE_ENCODER_LATENT_DIM 32
#endif

class CLSTMRegimeEncoder
{
private:
   CLogger* m_log;
   bool     m_loaded;
   string   m_model_path;
   int      m_latent_dim;

   void WarnNotLoaded(const string where)
   {
      if(m_log != NULL)
         m_log.Warn("encoder_not_loaded:" + where);
   }

   bool Softmax5(const double &logits[], double &probs[])
   {
      if(ArraySize(logits) < WISE_NUM_REGIMES) return false;
      ArrayResize(probs, WISE_NUM_REGIMES);
      double mx = logits[0];
      for(int i = 1; i < WISE_NUM_REGIMES; i++)
         if(logits[i] > mx) mx = logits[i];
      double sum = 0.0;
      for(int i = 0; i < WISE_NUM_REGIMES; i++)
      {
         double e = MathExp(logits[i] - mx);
         probs[i] = e;
         sum += e;
      }
      if(sum <= 0.0) return false;
      for(int i = 0; i < WISE_NUM_REGIMES; i++)
         probs[i] /= sum;
      return true;
   }

public:
   CLSTMRegimeEncoder()
   {
      m_log = CLogger::Instance();
      m_loaded = false;
      m_model_path = "";
      m_latent_dim = WISE_ENCODER_LATENT_DIM;
   }

   ~CLSTMRegimeEncoder()
   {
      Deinit();
   }

   bool Init(string model_path)
   {
      m_model_path = model_path;
      m_loaded = false;
      if(StringLen(model_path) == 0)
      {
         WarnNotLoaded("init_empty_path");
         return false;
      }
      if(!FileIsExist(model_path))
      {
         WarnNotLoaded("init_missing_file:" + model_path);
         return false;
      }
      // Phase 2 port: wire ArticleML/NeuroNet.mqh encoder load here.
      //   m_net.Load(model_path);
      //   m_loaded = m_net.IsReady();
      m_loaded = true;
      return m_loaded;
   }

   void Deinit()
   {
      // Phase 2 port: m_net.Release();
      m_loaded = false;
      m_model_path = "";
   }

   bool Encode(const double &features[], double &latent_out[])
   {
      if(!m_loaded)
      {
         WarnNotLoaded("encode");
         ArrayResize(latent_out, 0);
         return false;
      }
      // Phase 2 port:
      //   ArrayResize(latent_out, m_latent_dim);
      //   m_net.Forward(features, latent_out);
      ArrayResize(latent_out, 0);
      return false;
   }

   bool PredictRegime(const double &features[], double &regime_probs[])
   {
      if(!m_loaded)
      {
         WarnNotLoaded("predict_regime");
         ArrayResize(regime_probs, WISE_NUM_REGIMES);
         for(int i = 0; i < WISE_NUM_REGIMES; i++) regime_probs[i] = 0.0;
         return false;
      }
      // Phase 2 port:
      //   double logits[];
      //   m_net.Forward(features, logits);
      //   return Softmax5(logits, regime_probs);
      double logits[];
      ArrayResize(logits, WISE_NUM_REGIMES);
      for(int i = 0; i < WISE_NUM_REGIMES; i++) logits[i] = 0.0;
      ArrayResize(regime_probs, WISE_NUM_REGIMES);
      for(int i = 0; i < WISE_NUM_REGIMES; i++) regime_probs[i] = 0.0;
      return false;
   }

   bool IsLoaded() const { return m_loaded; }
   int  LatentDim() const { return m_latent_dim; }
};

#endif