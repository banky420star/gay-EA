#ifndef WISEEA_CHARTDASHBOARD_MQH
#define WISEEA_CHARTDASHBOARD_MQH

#include "../Core/Config.mqh"
#include "../Core/Logger.mqh"

class CChartDashboard
{
private:
   long   m_chart_id;
   bool   m_inited;
   int    m_x;
   int    m_y;
   int    m_row_h;
   int    m_panel_w;
   int    m_label_w;
   int    m_font_size;
   color  m_text_clr;
   color  m_panel_clr;
   color  m_value_clr;
   color  m_warn_clr;

   string Pfx() const { return "WiseEA_DASH_"; }

   string FieldName(const string key) const { return Pfx() + key; }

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
      ObjectSetInteger(m_chart_id, name, OBJPROP_BACK, false);
      ObjectSetInteger(m_chart_id, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(m_chart_id, name, OBJPROP_HIDDEN, true);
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

   void CreateRow(const string key, const string label, int row_index)
   {
      int y = m_y + 6 + row_index * m_row_h;
      CreateLabel(Pfx() + "lbl_" + key, m_x + 8, y, label, m_text_clr, m_font_size);
      CreateLabel(FieldName(key), m_x + 8 + m_label_w, y, "-", m_value_clr, m_font_size);
   }

public:
   CChartDashboard()
   {
      m_chart_id  = 0;
      m_inited    = false;
      m_x         = 10;
      m_y         = 20;
      m_row_h     = 16;
      m_panel_w   = 320;
      m_label_w   = 130;
      m_font_size = 9;
      m_text_clr  = clrSilver;
      m_panel_clr = C'20,22,28';
      m_value_clr = clrWhite;
      m_warn_clr  = clrOrange;
   }

   bool Init(long chart_id, const SConfig &cfg)
   {
      m_chart_id = chart_id;
      m_inited   = true;
      ChartSetInteger(m_chart_id, CHART_SHOW_OBJECT_DESCR, false);
      Render();
      CLogger::Instance().Info("ChartDashboard initialized");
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

   void Render()
   {
      if(!m_inited) return;
      CreatePanel(Pfx() + "panel", m_x, m_y, m_panel_w, 12 * m_row_h + 8, m_panel_clr);
      CreateLabel(Pfx() + "title", m_x + 8, m_y + 2, "WiseEA Operator Dashboard", clrAqua, m_font_size);
      CreateRow("mode",        "Mode:",              1);
      CreateRow("balance",     "Balance:",           2);
      CreateRow("equity",      "Equity:",            3);
      CreateRow("floating",    "Floating P/L:",      4);
      CreateRow("daily",       "Daily P/L:",         5);
      CreateRow("drawdown",    "Drawdown %:",        6);
      CreateRow("opentrades",  "Open trades:",       7);
      CreateRow("spread",      "Spread:",            8);
      CreateRow("state",       "Market state:",      9);
      CreateRow("lastsignal",  "Last signal:",       10);
      CreateRow("lastblock",   "Last blocked:",      11);
   }

   void UpdateField(string key, string value)
   {
      if(!m_inited) return;
      string nm = FieldName(key);
      if(ObjectFind(m_chart_id, nm) < 0) return;
      ObjectSetString(m_chart_id, nm, OBJPROP_TEXT, value);
   }

   void UpdateFieldColor(string key, color clr)
   {
      if(!m_inited) return;
      string nm = FieldName(key);
      if(ObjectFind(m_chart_id, nm) < 0) return;
      ObjectSetInteger(m_chart_id, nm, OBJPROP_COLOR, clr);
   }
};

#endif