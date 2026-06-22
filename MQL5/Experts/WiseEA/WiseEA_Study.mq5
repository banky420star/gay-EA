#property strict
#property version   "1.00"
#property copyright "WiseEA"
#property link      ""

//+------------------------------------------------------------------+
//| StudyEA                                                          |
//| Role: OFFLINE training (spec section 3). Reads datasets from     |
//| MQL5/Files/WiseEA/datasets/*.csv (or ArticleML ExperienceBuffer  |
//| binary buffers) and trains the encoder / director / critic       |
//| models, writing trained weights to                               |
//|   MQL5/Files/WiseEA/models/model_encoder.nnw                    |
//|   MQL5/Files/WiseEA/models/model_director.nnw                   |
//|   MQL5/Files/WiseEA/models/model_critic.nnw                     |
//| and metadata to model_metadata.csv.                              |
//| Phase 1: scaffold only - the training routine is a stub that     |
//| logs "training not implemented" and writes placeholder files.   |
//| Wire ArticleML/NeuroNet.mqh + Storage/ModelStore.mqh in Phase 2. |
//+------------------------------------------------------------------+

#include <WiseEA/Core/Types.mqh>
#include <WiseEA/Core/Utils.mqh>
#include <WiseEA/Core/Logger.mqh>
#include <WiseEA/ML/MLTypes.mqh>
#include <WiseEA/ML/ExperienceBuffer.mqh>
#include <WiseEA/ArticleML/NeuroNet.mqh>
#include <WiseEA/ArticleML/Trajectory.mqh>
#include <WiseEA/Storage/ModelStore.mqh>

input string InpDatasetGlob     = "WiseEA\\datasets\\research_*.csv"; // Dataset glob (relative to MQL5/Files)
input int    InpEpochs           = 50;       // Training epochs
input double InpLearningRate     = 0.001;    // Learning rate
input int    InpBatchSize        = 64;       // Mini-batch size
input int    InpLogLevel         = LVL_INFO; // Log verbosity
input string InpModelVersion     = "stub-v0.1"; // Metadata version tag

#define STUDY_MAX_DATASETS 64

string   g_datasetFiles[STUDY_MAX_DATASETS];
int      g_datasetSampleCounts[STUDY_MAX_DATASETS];
int      g_datasetCount       = 0;
int      g_totalSamples       = 0;
int      g_batchesRun         = 0;
int      g_epochTicks         = 0;
int      g_ticksPerBatch      = 1;
datetime g_initTime           = 0;

int OnInit()
{
   CLogger::Instance().SetSource("StudyEA");
   CLogger::Instance().SetLevel(InpLogLevel);
   g_initTime = TimeCurrent();

   CLogger::Instance().Info("StudyEA init mode=OFFLINE_TRAIN" +
                            " epochs=" + IntegerToString(InpEpochs) +
                            " lr=" + DoubleStr(InpLearningRate, 6) +
                            " batch=" + IntegerToString(InpBatchSize) +
                            " glob=\"" + InpDatasetGlob + "\"");

   ScanDatasets();

   if(g_datasetCount == 0)
   {
      CLogger::Instance().Warn("StudyEA: no datasets matched glob - will run training stub against zero samples");
   }
   else
   {
      CLogger::Instance().Info("StudyEA: matched " + IntegerToString(g_datasetCount) +
                               " dataset(s), total samples=" + IntegerToString(g_totalSamples));
   }

   EnsureModelsDir();
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   CLogger::Instance().Info("StudyEA deinit reason=" + IntegerToString(reason) +
                            " batches_run=" + IntegerToString(g_batchesRun));

   WritePlaceholderModels();
   WriteModelMetadata(g_totalSamples, 0.0,
                      "Phase 1 scaffold - replace with real training");
}

void OnTick()
{
   if(g_epochTicks < InpEpochs)
   {
      TrainOneBatchStub();
      g_batchesRun++;
      g_epochTicks++;
   }
}

//+------------------------------------------------------------------+
//| Dataset discovery                                                |
//+------------------------------------------------------------------+
void ScanDatasets()
{
   g_datasetCount = 0;
   g_totalSamples = 0;

   string name;
   long   handle = FileFindFirst(InpDatasetGlob, name);
   if(handle == INVALID_HANDLE)
   {
      CLogger::Instance().Warn("StudyEA: FileFindFirst failed for glob \"" + InpDatasetGlob + "\"");
      return;
   }

   do
   {
      if(g_datasetCount >= STUDY_MAX_DATASETS)
      {
         CLogger::Instance().Warn("StudyEA: dataset cap reached (" + IntegerToString(STUDY_MAX_DATASETS) + ")");
         break;
      }
      string full = "WiseEA\\datasets\\" + name;
      int samples = CountCsvSamples(full);
      g_datasetFiles[g_datasetCount]        = full;
      g_datasetSampleCounts[g_datasetCount] = samples;
      g_datasetCount++;
      g_totalSamples += samples;
      CLogger::Instance().Info("StudyEA: dataset[" + IntegerToString(g_datasetCount - 1) +
                               "]=" + name + " samples=" + IntegerToString(samples));
   }
   while(FileFindNext(handle, name));
   FileFindClose(handle);
}

int CountCsvSamples(const string path)
{
   int h = FileOpen(path, FILE_READ | FILE_CSV | FILE_ANSI, ',');
   if(h == INVALID_HANDLE) return 0;
   int count = 0;
   bool firstLine = true;
   while(!FileIsEnding(h))
   {
      string line = FileReadString(h);
      if(firstLine)
      {
         firstLine = false;
         if(StringLen(line) > 0 && StringFind(line, "time") == 0)
            continue;
      }
      if(StringLen(line) > 0)
         count++;
   }
   FileClose(h);
   return count;
}

//+------------------------------------------------------------------+
//| Phase 1 training stub                                            |
//| Phase 2: wire ArticleML/NeuroNet.mqh - build encoder/director/   |
//| critic nets, run forward/backward over ExperienceSample batches, |
//| persist via Storage/ModelStore.mqh.                              |
//+------------------------------------------------------------------+
void TrainOneBatchStub()
{
   CLogger::Instance().Debug("StudyEA: training not implemented - wire ArticleML/NeuroNet.mqh in Phase 2 (batch=" +
                             IntegerToString(g_batchesRun) + ")");
}

//+------------------------------------------------------------------+
//| Placeholder model artifacts                                      |
//+------------------------------------------------------------------+
void EnsureModelsDir()
{
   string dummy = "WiseEA\\models\\.keep";
   int h = FileOpen(dummy, FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(h != INVALID_HANDLE)
   {
      FileWriteString(h, "placeholder\n");
      FileClose(h);
   }
}

void WritePlaceholderModels()
{
   WritePlaceholderNnw("WiseEA\\models\\model_encoder.nnw");
   WritePlaceholderNnw("WiseEA\\models\\model_director.nnw");
   WritePlaceholderNnw("WiseEA\\models\\model_critic.nnw");
   CLogger::Instance().Info("StudyEA: wrote placeholder model files (STUB_TRAINING)");
}

void WritePlaceholderNnw(const string path)
{
   int h = FileOpen(path, FILE_WRITE | FILE_BIN);
   if(h == INVALID_HANDLE)
   {
      CLogger::Instance().Error("StudyEA: failed to write " + path);
      return;
   }
   FileWriteString(h, "STUB_TRAINING placeholder - Phase 1 scaffold\n");
   FileClose(h);
}

void WriteModelMetadata(int sampleCount, double trainingLoss, const string notes)
{
   string path = "WiseEA\\models\\model_metadata.csv";
   int h = FileOpen(path, FILE_WRITE | FILE_CSV | FILE_ANSI, ',');
   if(h == INVALID_HANDLE)
   {
      CLogger::Instance().Error("StudyEA: failed to write model_metadata.csv");
      return;
   }
   FileWriteString(h, "version,trained_at,sample_count,training_loss,notes\n");
   FileWriteString(h, InpModelVersion + "," +
                   TimeStr(g_initTime) + "," +
                   IntegerToString(sampleCount) + "," +
                   DoubleStr(trainingLoss, 6) + "," +
                   notes + "\n");
   FileClose(h);
   CLogger::Instance().Info("StudyEA: wrote model_metadata.csv version=" + InpModelVersion);
}