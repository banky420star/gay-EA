#ifndef WISEEA_EVENTFEED_MQH
#define WISEEA_EVENTFEED_MQH

#include "../Core/Logger.mqh"

class CEventFeed
{
private:
   long   m_chart_id;
   bool   m_inited;
   int    m_x;
   int    m_y;
   int    m_row_h;
   int    m_max_rows;
   int    m_panel_w;
   int    m_font_size;
   color  m_text_clr;
   color  m_panel_clr;
   color  m_title_clr;
   color  m_ts_clr;

   string m_ts_buf[];
   string m_msg_buf[];
   int    m_head;
   int    m_count;

   string Pfx() const { return "WiseEA_FEED_"; }

   void CreatePanel(const string name, int x, int y, int w, int h, color bg)
   {
      if(ObjectFind(m_chart_id, name) < 0)
         ObjectCreate(m_chart_id, name, OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(m_chart_id, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(m_chart_id, name, OBJPROP_XDISTANCE, x);
      ObjectSetInteger(m_chart_id, name, OBJPROP_YDISTANCE, y);
      ObjectSetInteger(m_chart_id, name, OBJPROP_XSIZE, w);
      ObjectSetInteger(m_chart_id, name, OBJPROP_YSIZE, h);
      ObjectSetInteger(m_chart_id, name, OBJPROP_BGCOLOR, bg);
      ObjectSetInteger(m_chart_id, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
      ObjectSetInteger(m_chart_id, name, OBJPROP_WIDTH, 1);
      ObjectSetInteger(m_chart_id, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(m_chart_id, name, OBJPROP_HIDDEN, true);
      ObjectSetInteger(m_chart_id, name, OBJPROP_BACK, false);
   }

   void CreateLabel(const string name, int x, int y, const string text, color clr, int size)
   {
      if(ObjectFind(m_chart_id, name) < 0)
         ObjectCreate(m_chart_id, name, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(m_chart_id, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(m_chart_id, name, OBJPROP_XDISTANCE, x);
      ObjectSetInteger(m_chart_id, name, OBJPROP_YDISTANCE, y);
      ObjectSetString(m_chart_id, name, OBJPROP_TEXT, text);
      ObjectSetString(m_chart_id, name, OBJPROP_FONT, "Consolas");
      ObjectSetInteger(m_chart_id, name, OBJPROP_FONTSIZE, size);
      ObjectSetInteger(m_chart_id, name, OBJPROP_COLOR, clr);
      ObjectSetInteger(m_chart_id, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(m_chart_id, name, OBJPROP_HIDDEN, true);
      ObjectSetInteger(m_chart_id, name, OBJPROP_BACK, false);
   }

   void Redraw()
   {
      if(!m_inited) return;
      for(int i = 0; i < m_max_rows; i++)
      {
         string nm = Pfx() + "row_" + IntegerToString(i);
         if(ObjectFind(m_chart_id, nm) < 0)
            CreateLabel(nm, m_x + 8, m_y + 18 + i * m_row_h, "", m_text_clr, m_font_size);
         string line = "";
         color  clr  = m_text_clr;
         if(i < m_count)
         {
            int idx = (m_head + i) % m_max_rows;
            if(m_ts_buf[idx] != "")
               line = m_ts_buf[idx] + "  " + m_msg_buf[idx];
            else
               line = m_msg_buf[idx];
            clr = m_text_clr;
         }
         ObjectSetString(m_chart_id, nm, OBJPROP_TEXT, line);
         ObjectSetInteger(m_chart_id, nm, OBJPROP_COLOR, clr);
      }
   }

public:
   CEventFeed()
   {
      m_chart_id  = 0;
      m_inited    = false;
      m_x         = 360;
      m_y         = 20;
      m_row_h     = 14;
      m_max_rows  = 20;
      m_panel_w   = 520;
      m_font_size = 9;
      m_text_clr  = clrLightGray;
      m_panel_clr = C'18,20,26';
      m_title_clr = clrAqua;
      m_ts_clr    = clrSilver;
      m_head      = 0;
      m_count     = 0;
      ArrayResize(m_ts_buf, m_max_rows);
      ArrayResize(m_msg_buf, m_max_rows);
      for(int i = 0; i < m_max_rows; i++)
      {
         m_ts_buf[i]  = "";
         m_msg_buf[i] = "";
      }
   }

   bool Init(long chart_id)
   {
      m_chart_id = chart_id;
      m_inited   = true;
      int panel_h = 18 + m_max_rows * m_row_h + 6;
      CreatePanel(Pfx() + "panel", m_x, m_y, m_panel_w, panel_h, m_panel_clr);
      CreateLabel(Pfx() + "title", m_x + 8, m_y + 2, "Event Feed", m_title_clr, m_font_size);
      Redraw();
      CLogger::Instance().Info("EventFeed initialized");
      return true;
   }

   void Deinit()
   {
      if(!m_inited) return;
      int total = ObjectsTotal(m_chart_id, -1, -1);
      for(int i = total - 1; i >= 0; i--)
      {
         string nm = ObjectName(m_chart_id, i, -1, -1);
         if(StringFind(nm, Pfx()) == 0)
            ObjectDelete(m_chart_id, nm);
      }
      m_inited = false;
   }

   void Push(string timestamp, string message)
   {
      int idx;
      if(m_count < m_max_rows)
      {
         idx = m_count;
         m_count++;
      }
      else
      {
         idx = m_head;
         m_head = (m_head + 1) % m_max_rows;
      }
      m_ts_buf[idx]  = timestamp;
      m_msg_buf[idx] = message;
      Redraw();
   }
};

#endif