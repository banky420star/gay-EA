#property strict
#property version   "1.00"
#property copyright "WiseEA"
#property link      ""

//+------------------------------------------------------------------+
//| StudyOnlineEA                                                    |
//| Role: ONLINE fine-tuning (spec section 3). Demo / Strategy Tester |
//| only - NO live trading. After each InpUpdateEveryBars-th bar,     |
//| pull recent samples from an ExperienceBuffer and fine-tune the   |
//| Actor under Director + Critic supervision, with periodic soft    |
//| updates (tau) to target model weights. Save updated models +     |
//| metadata on deinit.                                              |
//| Phase 1: scaffold only - fine-tune routine is a stub that logs   |
//| "online fine-tune not implemented - wire ArticleML in Phase 2".  |
//+------------------------------------------------------------------+

#include <WiseEA/Core/Types.mqh>
#include <WiseEA/Core/Utils.mqh>
#include <WiseEA/Core/Logger.mqh>
#include <WiseEA/ML/MLTypes.mqh>
#include <WiseEA/ML/ExperienceBuffer.mqh>
#include <WiseEA/ArticleML/NeuroNet.mqh>
#include <WiseEA/ArticleML/Trajectory.mqh>
#include <WiseEA/Storage/ModelStore.mqh>

input int    InpUpdateEveryBars  = 10;        // Fine-tune every N bars
input double InpSoftUpdateTau    = 0.005;     // Soft update coefficient for target nets
input int    InpMinNewSamples    = 100;       // Min new samples required before a fine-tune step
input int    InpLogLevel         = LVL_INFO;  // Log verbosity
input string InpModelVersion     = "stub-online-v0.1"; // Metadata version tag
input string InpBufferFile       = "WiseEA\\datasets\\buffer.bin"; // ExperienceBuffer binary file

CExperienceBuffer *g_buffer = NULL;
datetime g_lastBarTime    = 0;
int      g_barsSeen       = 0;
int      g_fineTuneSteps  = 0;
int      g_totalSamples   = 0;
bool     g_modelsLoaded   = false;
datetime g_initTime       = 0;

int OnInit()
{
   CLogger::Instance().SetSource("StudyOnlineEA");
   CLogger::Instance().SetLevel(InpLogLevel);
   g_initTime = TimeCurrent();

   if(!EnsureDemoOrTester())
   {
      CLogger::Instance().Error("StudyOnlineEA: ABORT - account is real money or environment not demo/tester");
      return INIT_FAILED;
   }

   CLogger::Instance().Info("StudyOnlineEA init mode=ONLINE_FINETUNE" +
                            " update_every=" + IntegerToString(InpUpdateEveryBars) +
                            " tau=" + DoubleStr(InpSoftUpdateTau, 6) +
                            " min_new=" + IntegerToString(InpMinNewSamples));

   if(!LoadExistingModels())
   {
      CLogger::Instance().Error("StudyOnlineEA: missing model files in WiseEA\\models\\ - run StudyEA first");
      return INIT_FAILED;
   }
   g_modelsLoaded = true;

   g_buffer = new CExperienceBuffer();
   if(StringLen(InpBufferFile) > 0)
   {
      if(g_buffer.Load(InpBufferFile))
      {
         g_totalSamples = g_buffer.Size();
         CLogger::Instance().Info("StudyOnlineEA: loaded ExperienceBuffer size=" +
                                  IntegerToString(g_totalSamples) + " from " + InpBufferFile);
      }
      else
      {
         g_buffer.Init(100000);
         CLogger::Instance().Warn("StudyOnlineEA: ExperienceBuffer load failed - starting empty (will accumulate via research logger in Phase 2)");
      }
   }
   else
   {
      g_buffer.Init(100000);
   }

   g_lastBarTime = iTime(_Symbol, _Period, 0);
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   CLogger::Instance().Info("StudyOnlineEA deinit reason=" + IntegerToString(reason) +
                            " finetune_steps=" + IntegerToString(g_fineTuneSteps) +
                            " buffer_size=" + IntegerToString((g_buffer != NULL) ? g_buffer.Size() : 0));

   SaveUpdatedModels();
   WriteModelMetadata(g_totalSamples, 0.0,
                      "Phase 1 scaffold - online fine-tune stub; replace with real ArticleML training");

   if(g_buffer != NULL)
   {
      if(StringLen(InpBufferFile) > 0)
         g_buffer.Save(InpBufferFile);
      delete g_buffer;
      g_buffer = NULL;
   }
}

void OnTick()
{
   if(!MQLInfoInteger(MQL_TESTER) && !TerminalInfoInteger(TERMINAL_CONNECTED))
      return;

   if(!EnsureDemoOrTester())
   {
      CLogger::Instance().Error("StudyOnlineEA: account switched to REAL mode - halting");
      ExpertRemove();
      return;
   }

   if(!g_modelsLoaded) return;

   datetime curBar = iTime(_Symbol, _Period, 0);
   if(curBar == 0) return;
   if(curBar == g_lastBarTime) return;

   g_lastBarTime = curBar;
   g_barsSeen++;

   if(g_barsSeen < InpUpdateEveryBars) return;
   g_barsSeen = 0;

   if(g_buffer == NULL || g_buffer.Size() < InpMinNewSamples)
   {
      CLogger::Instance().Debug("StudyOnlineEA: skipping fine-tune - buffer size " +
                                IntegerToString((g_buffer != NULL) ? g_buffer.Size() : 0) +
                                " < min " + IntegerToString(InpMinNewSamples));
      return;
   }

   OnlineFineTuneStub();
   SoftUpdateTargetsStub();
   g_fineTuneSteps++;
}

//+------------------------------------------------------------------+
//| Environment guards                                               |
//+------------------------------------------------------------------+
bool EnsureDemoOrTester()
{
   if(MQLInfoInteger(MQL_TESTER)) return true;
   if(AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_REAL) return false;
   return true;
}

bool LoadExistingModels()
{
   bool okEncoder = FileIsExist("WiseEA\\models\\model_encoder.nnw");
   bool okDirector = FileIsExist("WiseEA\\models\\model_director.nnw");
   bool okCritic = FileIsExist("WiseEA\\models\\model_critic.nnw");
   bool okMeta = FileIsExist("WiseEA\\models\\model_metadata.csv");

   if(!okEncoder || !okDirector || !okCritic)
   {
      CLogger::Instance().Error("StudyOnlineEA: missing model files (" +
                                "encoder=" + (okEncoder ? "1" : "0") +
                                " director=" + (okDirector ? "1" : "0") +
                                " critic=" + (okCritic ? "1" : "0") + ")");
      return false;
   }
   CLogger::Instance().Info("StudyOnlineEA: found existing models (metadata=" + (okMeta ? "1" : "0") + ")");
   return true;
}

//+------------------------------------------------------------------+
//| Phase 1 fine-tune stub                                           |
//| Phase 2: wire ArticleML/NeuroNet.mqh - sample mini-batch from    |
//| g_buffer, compute Actor / Director / Critic losses, backprop,    |
//| apply optimizer step. Soft-update target nets by tau.            |
//+------------------------------------------------------------------+
void OnlineFineTuneStub()
{
   CLogger::Instance().Debug("StudyOnlineEA: online fine-tune not implemented - wire ArticleML in Phase 2 (step=" +
                             IntegerToString(g_fineTuneSteps) + ")");
}

void SoftUpdateTargetsStub()
{
   CLogger::Instance().Debug("StudyOnlineEA: soft target update tau=" + DoubleStr(InpSoftUpdateTau, 6) +
                             " (stub - no-op in Phase 1)");
}

//+------------------------------------------------------------------+
//| Persist updated models + metadata                                |
//+------------------------------------------------------------------+
void SaveUpdatedModels()
{
   CLogger::Instance().Info("StudyOnlineEA: saving models (stub - leaving placeholder files in place)");
}

void WriteModelMetadata(int sampleCount, double trainingLoss, const string notes)
{
   string path = "WiseEA\\models\\model_metadata.csv";
   int h = FileOpen(path, FILE_WRITE | FILE_CSV | FILE_ANSI, ',');
   if(h == INVALID_HANDLE)
   {
      CLogger::Instance().Error("StudyOnlineEA: failed to write model_metadata.csv");
      return;
   }
   FileWriteString(h, "version,trained_at,sample_count,training_loss,notes\n");
   FileWriteString(h, InpModelVersion + "," +
                   TimeStr(g_initTime) + "," +
                   IntegerToString(sampleCount) + "," +
                   DoubleStr(trainingLoss, 6) + "," +
                   notes + "\n");
   FileClose(h);
   CLogger::Instance().Info("StudyOnlineEA: wrote model_metadata.csv version=" + InpModelVersion);
}