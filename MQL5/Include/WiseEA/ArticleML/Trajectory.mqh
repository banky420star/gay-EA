// ArticleML/Trajectory.mqh — INTERFACE STUB.
// Replace with the article's Trajectory.mqh from https://www.mql5.com/en/articles/17939
// when the package is downloaded. This stub preserves the API surface so downstream
// modules (LSTMRegimeEncoder, MLModelManager) compile against the expected interface.
#ifndef WISEEA_TRAJECTORY_MQH
#define WISEEA_TRAJECTORY_MQH

class CTrajectory
{
public:
   bool Init(int state_dim, int action_dim, int max_length)
   {
      Print("[Trajectory.STUB] Init not implemented");
      return false;
   }
   void AddState(const double &state[])
   {
      Print("[Trajectory.STUB] AddState not implemented");
   }
   void AddAction(int action_idx)
   {
      Print("[Trajectory.STUB] AddAction not implemented");
   }
   void AddReward(double reward)
   {
      Print("[Trajectory.STUB] AddReward not implemented");
   }
   void Clear()
   {
      Print("[Trajectory.STUB] Clear not implemented");
   }
   int Length()
   {
      Print("[Trajectory.STUB] Length not implemented");
      return 0;
   }
   bool GetState(int idx, double &out[])
   {
      Print("[Trajectory.STUB] GetState not implemented");
      return false;
   }
   int GetAction(int idx)
   {
      Print("[Trajectory.STUB] GetAction not implemented");
      return 0;
   }
   double GetReward(int idx)
   {
      Print("[Trajectory.STUB] GetReward not implemented");
      return 0.0;
   }
   double CumulativeReward()
   {
      Print("[Trajectory.STUB] CumulativeReward not implemented");
      return 0.0;
   }
   bool Save(string filepath)
   {
      Print("[Trajectory.STUB] Save not implemented");
      return false;
   }
   bool Load(string filepath)
   {
      Print("[Trajectory.STUB] Load not implemented");
      return false;
   }
};

#endif