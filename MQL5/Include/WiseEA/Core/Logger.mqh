#ifndef WISEEA_LOGGER_MQH
#define WISEEA_LOGGER_MQH

#include "Utils.mqh"

enum ENUM_LOG_LEVEL
{
   LVL_DEBUG = 0,
   LVL_INFO  = 1,
   LVL_WARN  = 2,
   LVL_ERROR = 3
};

class CLogger
{
private:
   string   m_source;
   int      m_level;
   string   m_path;

   CLogger() { m_source = "WiseEA"; m_level = LVL_INFO; m_path = "WiseEA\\events.csv"; }

public:
   static CLogger* Instance()
   {
      static CLogger inst;
      return GetPointer(inst);
   }

   void   SetSource(const string s) { m_source = s; }
   void   SetLevel(int lvl)         { m_level = lvl; }
   int    Level() const             { return m_level; }

   void Info(const string msg)  { Write(LVL_INFO,  m_source, msg); }
   void Warn(const string msg)  { Write(LVL_WARN,  m_source, msg); }
   void Error(const string msg) { Write(LVL_ERROR, m_source, msg); }
   void Debug(const string msg) { Write(LVL_DEBUG, m_source, msg); }

   void Write(int lvl, const string src, const string msg)
   {
      if(lvl < m_level) return;
      string lvlStr = LevelStr(lvl);
      string ts = TimeStr(TimeCurrent());
      string line = ts + "," + lvlStr + "," + src + "," + Sanitize(msg);
      Print(line);
      AppendFile(line);
   }

private:
   static string LevelStr(int lvl)
   {
      switch(lvl)
      {
         case LVL_DEBUG: return "DEBUG";
         case LVL_INFO:  return "INFO";
         case LVL_WARN:  return "WARN";
         case LVL_ERROR: return "ERROR";
      }
      return "INFO";
   }

   static string Sanitize(const string s)
   {
      string out = s;
      StringReplace(out, ",", ";");
      StringReplace(out, "\n", " ");
      StringReplace(out, "\r", " ");
      return out;
   }

   void AppendFile(const string line)
   {
      int h = FileOpen(m_path, FILE_WRITE|FILE_READ|FILE_CSV|FILE_ANSI, ',');
      if(h == INVALID_HANDLE)
         return;
      FileSeek(h, 0, SEEK_END);
      FileWriteString(h, line + "\n");
      FileClose(h);
   }
};

#endif