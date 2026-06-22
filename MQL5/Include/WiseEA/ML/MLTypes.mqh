#ifndef WISEEA_MLTYPES_MQH
#define WISEEA_MLTYPES_MQH

#include "../Core/Types.mqh"

// Input vector size for the encoder network.
// FeatureBuilder emits 1536 features; MLInputBuilder appends 16 scalar extras
// (account/regime/health context). Keep in sync with those modules.
#define WISE_MODEL_INPUT_SIZE    1552

#define WISE_NUM_REGIMES         5

enum ENUM_ML_MODE
{
   ML_DUMMY,
   ML_ARTICLE
};

struct ExperienceSample
{
   double               features[];
   ENUM_WISE_DIRECTION  direction;
   double               reward;
   double               r_multiple;
   int                  bars_held;
   datetime             timestamp;
   string               strategy_id;
   ENUM_MARKET_REGIME   regime;
};

struct ModelMetadata
{
   string               version;
   datetime             trained_at;
   int                  sample_count;
   double               training_loss;
   string               notes;
};

#endif