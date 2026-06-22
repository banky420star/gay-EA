// ArticleML/NeuroNet.mqh — INTERFACE STUB.
// Replace with the article's NeuroNet.mqh from https://www.mql5.com/en/articles/17939
// when the package is downloaded. This stub preserves the API surface so downstream
// modules (LSTMRegimeEncoder, MLModelManager) compile against the expected interface.
#ifndef WISEEA_NEURONET_MQH
#define WISEEA_NEURONET_MQH

class CNeuroNet
{
public:
   bool CreateFromFile(string model_file)
   {
      Print("[NeuroNet.STUB] CreateFromFile not implemented");
      return false;
   }
   bool CreateFromLayers(int &layer_sizes[], string &layer_types[])
   {
      Print("[NeuroNet.STUB] CreateFromLayers not implemented");
      return false;
   }
   void Free()
   {
      Print("[NeuroNet.STUB] Free not implemented");
   }
   bool Forward(const double &input[], double &output[])
   {
      Print("[NeuroNet.STUB] Forward not implemented");
      return false;
   }
   bool Backward(const double &target[], double learning_rate)
   {
      Print("[NeuroNet.STUB] Backward not implemented");
      return false;
   }
   double GetWeight(int layer, int i, int j)
   {
      Print("[NeuroNet.STUB] GetWeight not implemented");
      return 0.0;
   }
   bool SetWeight(int layer, int i, int j, double w)
   {
      Print("[NeuroNet.STUB] SetWeight not implemented");
      return false;
   }
   int InputSize()
   {
      Print("[NeuroNet.STUB] InputSize not implemented");
      return 0;
   }
   int OutputSize()
   {
      Print("[NeuroNet.STUB] OutputSize not implemented");
      return 0;
   }
   bool Save(string filepath)
   {
      Print("[NeuroNet.STUB] Save not implemented");
      return false;
   }
   double LastLoss()
   {
      Print("[NeuroNet.STUB] LastLoss not implemented");
      return 0.0;
   }
};

#endif