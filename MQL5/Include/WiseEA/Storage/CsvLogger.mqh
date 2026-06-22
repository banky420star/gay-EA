#ifndef WISEEA_CSVSTORE_MQH
#define WISEEA_CSVSTORE_MQH

#include "../Core/Utils.mqh"

class CCsvStore
{
public:
   string Row(const string &fields[])
   {
      string line = "";
      int n = ArraySize(fields);
      for(int i = 0; i < n; i++)
      {
         if(i > 0) line += ",";
         line += EscapeField(fields[i]);
      }
      return line;
   }

   bool Append(const string filepath, const string &fields[])
   {
      int h = FileOpen(filepath, FILE_WRITE|FILE_READ|FILE_CSV|FILE_ANSI, ',');
      if(h == INVALID_HANDLE)
         return false;
      FileSeek(h, 0, SEEK_END);
      FileWriteString(h, Row(fields) + "\n");
      FileClose(h);
      return true;
   }

   int ReadAll(const string filepath, string &rows[])
   {
      ArrayResize(rows, 0);
      if(!FileIsExist(filepath))
         return 0;
      int h = FileOpen(filepath, FILE_READ|FILE_TXT|FILE_ANSI);
      if(h == INVALID_HANDLE)
         return 0;
      int count = 0;
      while(!FileIsEnding(h))
      {
         string line = FileReadString(h);
         if(StringLen(line) == 0)
            continue;
         ArrayResize(rows, count + 1);
         rows[count] = line;
         count++;
      }
      FileClose(h);
      return count;
   }

   int ReadSince(const string filepath, datetime since_ts, string &rows[])
   {
      ArrayResize(rows, 0);
      if(!FileIsExist(filepath))
         return 0;
      int h = FileOpen(filepath, FILE_READ|FILE_TXT|FILE_ANSI);
      if(h == INVALID_HANDLE)
         return 0;
      int count = 0;
      while(!FileIsEnding(h))
      {
         string line = FileReadString(h);
         if(StringLen(line) == 0)
            continue;
         string parts[];
         int n = CsvSplit(line, parts);
         if(n < 1)
            continue;
         datetime ts = ParseTimestamp(parts[0]);
         if(ts >= since_ts)
         {
            ArrayResize(rows, count + 1);
            rows[count] = line;
            count++;
         }
      }
      FileClose(h);
      return count;
   }

private:
   static string EscapeField(const string s)
   {
      bool hasComma = (StringFind(s, ",") >= 0);
      bool hasNL    = (StringFind(s, "\n") >= 0) || (StringFind(s, "\r") >= 0);
      bool hasQuote = (StringFind(s, "\"") >= 0);
      if(!hasComma && !hasNL && !hasQuote)
         return s;
      string out = s;
      if(hasQuote)
      {
         string replaced = "";
         int len = StringLen(out);
         for(int i = 0; i < len; i++)
         {
            ushort ch = StringGetCharacter(out, i);
            if(ch == '"')
               replaced += "\"\"";
            else
               replaced += ShortToString(ch);
         }
         out = replaced;
      }
      return "\"" + out + "\"";
   }

   static datetime ParseTimestamp(const string s)
   {
      string t = s;
      StringTrimLeft(t);
      StringTrimRight(t);
      return StringToTime(t);
   }
};

#endif