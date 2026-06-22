#ifndef WISEEA_STATESTORE_MQH
#define WISEEA_STATESTORE_MQH

#include "../Core/Utils.mqh"

class CStateStore
{
private:
   string   m_path;
   string   m_keys[];
   string   m_vals[];
   int      m_count;

public:
   CStateStore()
   {
      m_path = "WiseEA\\state.csv";
      m_count = 0;
   }

   bool Init()
   {
      m_count = 0;
      ArrayResize(m_keys, 0);
      ArrayResize(m_vals, 0);
      if(!FileIsExist(m_path))
         return true;
      int h = FileOpen(m_path, FILE_READ|FILE_TXT|FILE_ANSI);
      if(h == INVALID_HANDLE)
         return false;
      while(!FileIsEnding(h))
      {
         string line = FileReadString(h);
         if(StringLen(line) == 0)
            continue;
         string parts[];
         int n = CsvSplit(line, parts);
         if(n < 2)
            continue;
         Put(parts[0], parts[1]);
      }
      FileClose(h);
      return true;
   }

   string Get(const string key, const string default_val = "")
   {
      int idx = Find(key);
      if(idx < 0)
         return default_val;
      return m_vals[idx];
   }

   double GetDouble(const string key, double default_val = 0.0)
   {
      int idx = Find(key);
      if(idx < 0)
         return default_val;
      return StringToDouble(m_vals[idx]);
   }

   long GetLong(const string key, long default_val = 0)
   {
      int idx = Find(key);
      if(idx < 0)
         return default_val;
      return (long)StringToInteger(m_vals[idx]);
   }

   void Set(const string key, const string value)
   {
      Put(key, value);
      Flush();
   }

   void SetDouble(const string key, double value)
   {
      Put(key, DoubleToString(value, 8));
      Flush();
   }

   void SetLong(const string key, long value)
   {
      Put(key, IntegerToString(value));
      Flush();
   }

private:
   int Find(const string key)
   {
      for(int i = 0; i < m_count; i++)
         if(m_keys[i] == key)
            return i;
      return -1;
   }

   void Put(const string key, const string value)
   {
      int idx = Find(key);
      if(idx >= 0)
      {
         m_vals[idx] = value;
         return;
      }
      ArrayResize(m_keys, m_count + 1);
      ArrayResize(m_vals, m_count + 1);
      m_keys[m_count] = key;
      m_vals[m_count] = value;
      m_count++;
   }

   void Flush()
   {
      int h = FileOpen(m_path, FILE_WRITE|FILE_CSV|FILE_ANSI, ',');
      if(h == INVALID_HANDLE)
         return;
      for(int i = 0; i < m_count; i++)
         FileWriteString(h, m_keys[i] + "," + m_vals[i] + "\n");
      FileClose(h);
   }
};

#endif