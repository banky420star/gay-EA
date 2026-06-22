#ifndef WISEEA_EXPERIENCEBUFFER_MQH
#define WISEEA_EXPERIENCEBUFFER_MQH

#include "../Core/Types.mqh"
#include "../Core/Utils.mqh"
#include "MLTypes.mqh"

// Binary serialization format (Files/WiseEA/datasets/buffer.bin):
//   header:  int magic=0x57455A42, int version=1, int capacity, int count
//   per sample:
//     int    features_count
//     double features[features_count]
//     int    direction (int form: 1=BUY, -1=SELL, 0=NONE)
//     double reward
//     double r_multiple
//     int    bars_held
//     long   timestamp (unix seconds)
//     string strategy_id  (int len + bytes)
//     int    regime
// Choosing binary over CSV: 100k samples * 1552 doubles is ~1.2GB as text,
// ~1.2GB raw doubles either way, but binary avoids parse overhead and
// preserves exact float precision.

class CExperienceBuffer
{
private:
   ExperienceSample   m_samples[];
   int                m_capacity;
   int                m_count;
   int                m_head;
   bool               m_initialized;

   void EnsureCapacity()
   {
      if(!m_initialized) return;
      if(ArraySize(m_samples) < m_capacity)
         ArrayResize(m_samples, m_capacity);
   }

public:
   CExperienceBuffer()
   {
      m_capacity = 100000;
      m_count = 0;
      m_head = 0;
      m_initialized = false;
   }

   ~CExperienceBuffer()
   {
   }

   bool Init(int capacity = 100000)
   {
      if(capacity <= 0)
         capacity = 100000;
      m_capacity = capacity;
      m_count = 0;
      m_head = 0;
      ArrayResize(m_samples, m_capacity);
      for(int i = 0; i < m_capacity; i++)
         ArrayResize(m_samples[i].features, 0);
      m_initialized = true;
      return true;
   }

   void Add(const ExperienceSample &s)
   {
      if(!m_initialized) Init(m_capacity);
      int idx = m_head;
      ArrayResize(m_samples[idx].features, ArraySize(s.features));
      for(int i = 0; i < ArraySize(s.features); i++)
         m_samples[idx].features[i] = s.features[i];
      m_samples[idx].direction = s.direction;
      m_samples[idx].reward = s.reward;
      m_samples[idx].r_multiple = s.r_multiple;
      m_samples[idx].bars_held = s.bars_held;
      m_samples[idx].timestamp = s.timestamp;
      m_samples[idx].strategy_id = s.strategy_id;
      m_samples[idx].regime = s.regime;

      m_head = (m_head + 1) % m_capacity;
      if(m_count < m_capacity)
         m_count++;
   }

   int Sample(int n, ExperienceSample &out[])
   {
      if(!m_initialized || m_count <= 0 || n <= 0)
      {
         ArrayResize(out, 0);
         return 0;
      }
      if(n > m_count) n = m_count;
      ArrayResize(out, n);

      // Random sample without replacement via partial Fisher-Yates over index pool.
      int pool[];
      ArrayResize(pool, m_count);
      for(int i = 0; i < m_count; i++) pool[i] = i;

      uint seed = (uint)TimeLocal() ^ (uint)GetTickCount();
      for(int k = 0; k < n; k++)
      {
         int range = m_count - k;
         if(range <= 0) break;
         uint r = RandomSeed(seed) % (uint)range;
         seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF;
         int picked = pool[r];
         pool[r] = pool[range - 1];

         CopySample(m_samples[picked], out[k]);
      }
      return n;
   }

   int Size() { return m_count; }

   void Clear()
   {
      m_count = 0;
      m_head = 0;
      for(int i = 0; i < ArraySize(m_samples); i++)
         ArrayResize(m_samples[i].features, 0);
   }

   void Save(string filepath)
   {
      if(!m_initialized) return;
      int h = FileOpen(filepath, FILE_WRITE | FILE_BIN);
      if(h == INVALID_HANDLE) return;

      FileWriteInteger(h, 0x57455A42);  // magic 'WEZB'
      FileWriteInteger(h, 1);           // version
      FileWriteInteger(h, m_capacity);
      FileWriteInteger(h, m_count);

      for(int i = 0; i < m_count; i++)
      {
         int idx = (m_head - 1 - i + m_capacity) % m_capacity;
         if(idx < 0) idx += m_capacity;
         WriteSample(h, m_samples[idx]);
      }
      FileClose(h);
   }

   bool Load(string filepath)
   {
      if(!m_initialized) Init(m_capacity);
      int h = FileOpen(filepath, FILE_READ | FILE_BIN);
      if(h == INVALID_HANDLE) return false;

      int magic = FileReadInteger(h);
      if(magic != 0x57455A42)
      {
         FileClose(h);
         return false;
      }
      int version = FileReadInteger(h);
      int capacity = FileReadInteger(h);
      int count = FileReadInteger(h);
      if(version != 1 || capacity <= 0 || count < 0)
      {
         FileClose(h);
         return false;
      }

      if(capacity != m_capacity) Init(capacity);

      for(int i = 0; i < count; i++)
      {
         ExperienceSample s;
         ZeroMemory(s);
         if(!ReadSample(h, s))
         {
            FileClose(h);
            return false;
         }
         Add(s);
      }
      FileClose(h);
      return true;
   }

private:
   void CopySample(ExperienceSample &src, ExperienceSample &dst)
   {
      ArrayResize(dst.features, ArraySize(src.features));
      for(int i = 0; i < ArraySize(src.features); i++)
         dst.features[i] = src.features[i];
      dst.direction = src.direction;
      dst.reward = src.reward;
      dst.r_multiple = src.r_multiple;
      dst.bars_held = src.bars_held;
      dst.timestamp = src.timestamp;
      dst.strategy_id = src.strategy_id;
      dst.regime = src.regime;
   }

   uint RandomSeed(uint s) { return (s * 1103515245 + 12345) & 0x7FFFFFFF; }

   void WriteSample(int h, ExperienceSample &s)
   {
      int fcount = ArraySize(s.features);
      FileWriteInteger(h, fcount);
      for(int i = 0; i < fcount; i++)
         FileWriteDouble(h, s.features[i]);
      FileWriteInteger(h, (int)s.direction);
      FileWriteDouble(h, s.reward);
      FileWriteDouble(h, s.r_multiple);
      FileWriteInteger(h, s.bars_held);
      FileWriteLong(h, (long)s.timestamp);
      WriteString(h, s.strategy_id);
      FileWriteInteger(h, (int)s.regime);
   }

   bool ReadSample(int h, ExperienceSample &s)
   {
      if(FileIsEnding(h)) return false;
      int fcount = FileReadInteger(h);
      if(fcount < 0 || fcount > WISE_MODEL_INPUT_SIZE * 4) return false;
      ArrayResize(s.features, fcount);
      for(int i = 0; i < fcount; i++)
         s.features[i] = FileReadDouble(h);
      s.direction = (ENUM_WISE_DIRECTION)FileReadInteger(h);
      s.reward = FileReadDouble(h);
      s.r_multiple = FileReadDouble(h);
      s.bars_held = FileReadInteger(h);
      s.timestamp = (datetime)FileReadLong(h);
      s.strategy_id = ReadString(h);
      s.regime = (ENUM_MARKET_REGIME)FileReadInteger(h);
      return true;
   }

   void WriteString(int h, string s)
   {
      int len = StringLen(s);
      FileWriteInteger(h, len);
      for(int i = 0; i < len; i++)
         FileWriteInteger(h, (int)StringGetCharacter(s, i));
   }

   string ReadString(int h)
   {
      int len = FileReadInteger(h);
      if(len <= 0) return "";
      string s = "";
      for(int i = 0; i < len; i++)
         s += ShortToString((ushort)FileReadInteger(h));
      return s;
   }
};

#endif