#ifndef WISEEA_MODELSTORE_MQH
#define WISEEA_MODELSTORE_MQH

// ModelStore — persists trained .nnw model files and metadata under Files/WiseEA/models/.

#include "../Core/Utils.mqh"
#include "../Core/Logger.mqh"
#include "../ML/MLTypes.mqh"

class CModelStore
{
private:
   string   m_base_path;
   string   m_roles[3];

public:
   CModelStore()
   {
      m_base_path = "WiseEA\\models";
      m_roles[0]  = "encoder";
      m_roles[1]  = "director";
      m_roles[2]  = "critic";
   }

   bool Init(string base_path = "WiseEA\\models")
   {
      m_base_path = base_path;
      if(!FolderCreate(m_base_path))
      {
         if(!FileIsExist(m_base_path + "\\"))
            return false;
      }
      return true;
   }

   string ModelPath(string role)
   {
      return m_base_path + "\\model_" + role + ".nnw";
   }

   bool ModelExists(string role)
   {
      return FileIsExist(ModelPath(role));
   }

   bool SaveMetadata(const ModelMetadata &m)
   {
      string path = m_base_path + "\\model_metadata.csv";
      int h = FileOpen(path, FILE_WRITE|FILE_CSV|FILE_ANSI, ',');
      if(h == INVALID_HANDLE)
         return false;
      FileWriteString(h, "version,trained_at,sample_count,training_loss,notes\n");
      string fields[5];
      fields[0] = m.version;
      fields[1] = TimeStr(m.trained_at);
      fields[2] = IntegerToString(m.sample_count);
      fields[3] = DoubleToString(m.training_loss, 8);
      fields[4] = m.notes;
      FileWriteString(h, Row(fields) + "\n");
      FileClose(h);
      return true;
   }

   bool LoadMetadata(ModelMetadata &out)
   {
      string path = m_base_path + "\\model_metadata.csv";
      if(!FileIsExist(path))
         return false;
      int h = FileOpen(path, FILE_READ|FILE_TXT|FILE_ANSI);
      if(h == INVALID_HANDLE)
         return false;
      string data_line = "";
      bool first = true;
      while(!FileIsEnding(h))
      {
         string line = FileReadString(h);
         if(StringLen(line) == 0)
            continue;
         if(first)
         {
            first = false;
            if(StringFind(line, "version") >= 0)
               continue;
         }
         data_line = line;
         break;
      }
      FileClose(h);
      if(StringLen(data_line) == 0)
         return false;
      string parts[];
      int n = CsvSplit(data_line, parts);
      if(n < 5)
         return false;
      out.version       = parts[0];
      out.trained_at    = StringToTime(parts[1]);
      out.sample_count  = (int)StringToInteger(parts[2]);
      out.training_loss = StringToDouble(parts[3]);
      out.notes         = parts[4];
      return true;
   }

   bool ListModels(string &roles[])
   {
      ArrayResize(roles, 0);
      int count = 0;
      for(int i = 0; i < 3; i++)
      {
         if(ModelExists(m_roles[i]))
         {
            ArrayResize(roles, count + 1);
            roles[count] = m_roles[i];
            count++;
         }
      }
      return count > 0;
   }

   bool DeleteAll()
   {
      for(int i = 0; i < 3; i++)
      {
         string p = ModelPath(m_roles[i]);
         if(FileIsExist(p))
         {
            if(!FileDelete(p))
            {
               CLogger::Instance().Warn("ModelStore: failed to delete " + p);
               return false;
            }
         }
      }
      string meta_path = m_base_path + "\\model_metadata.csv";
      if(FileIsExist(meta_path))
      {
         if(!FileDelete(meta_path))
         {
            CLogger::Instance().Warn("ModelStore: failed to delete " + meta_path);
            return false;
         }
      }
      if(!FolderClean(m_base_path))
      {
         CLogger::Instance().Warn("ModelStore: FolderClean failed for " + m_base_path);
         return false;
      }
      CLogger::Instance().Info("ModelStore: wiped " + m_base_path);
      return true;
   }

private:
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
};

#endif