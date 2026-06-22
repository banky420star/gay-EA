#ifndef WISEEA_BUTTONPANEL_MQH
#define WISEEA_BUTTONPANEL_MQH

#include "../Core/Logger.mqh"

enum ENUM_BUTTON_ACTION
{
   BTN_NONE = 0,
   BTN_PAUSE_ALL,
   BTN_RESUME,
   BTN_SAFE_MODE,
   BTN_CLOSE_ALL,
   BTN_REDUCE_RISK_50,
   BTN_RELOAD_SETTINGS,
   BTN_PAUSE_TREND,
   BTN_PAUSE_BREAKOUT,
   BTN_PAUSE_RANGE,
   BTN_PAUSE_REVERSAL
};

class CButtonPanel
{
private:
   long   m_chart_id;
   bool   m_inited;
   int    m_x;
   int    m_y;
   int    m_btn_w;
   int    m_btn_h;
   int    m_gap;
   int    m_cols;
   int    m_font_size;
   color  m_bg_clr;
   color  m_text_clr;

   struct BtnDef
   {
      string            name;
      string            label;
      ENUM_BUTTON_ACTION action;
   };
   BtnDef m_buttons[10];

   string Pfx() const { return "WiseEA_BTN_"; }

   void CreateButton(const string name, const string label, int x, int y)
   {
      if(ObjectFind(m_chart_id, name) < 0)
         ObjectCreate(m_chart_id, name, OBJ_BUTTON, 0, 0, 0);
      ObjectSetInteger(m_chart_id, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(m_chart_id, name, OBJPROP_XDISTANCE, x);
      ObjectSetInteger(m_chart_id, name, OBJPROP_YDISTANCE, y);
      ObjectSetInteger(m_chart_id, name, OBJPROP_XSIZE, m_btn_w);
      ObjectSetInteger(m_chart_id, name, OBJPROP_YSIZE, m_btn_h);
      ObjectSetString(m_chart_id, name, OBJPROP_TEXT, label);
      ObjectSetString(m_chart_id, name, OBJPROP_FONT, "Consolas");
      ObjectSetInteger(m_chart_id, name, OBJPROP_FONTSIZE, m_font_size);
      ObjectSetInteger(m_chart_id, name, OBJPROP_BGCOLOR, m_bg_clr);
      ObjectSetInteger(m_chart_id, name, OBJPROP_COLOR, m_text_clr);
      ObjectSetInteger(m_chart_id, name, OBJPROP_BORDER_COLOR, clrDimGray);
      ObjectSetInteger(m_chart_id, name, OBJPROP_STATE, false);
      ObjectSetInteger(m_chart_id, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(m_chart_id, name, OBJPROP_HIDDEN, false);
      ObjectSetInteger(m_chart_id, name, OBJPROP_BACK, false);
   }

public:
   CButtonPanel()
   {
      m_chart_id  = 0;
      m_inited    = false;
      m_x         = 10;
      m_y         = 250;
      m_btn_w     = 150;
      m_btn_h     = 22;
      m_gap       = 4;
      m_cols      = 2;
      m_font_size = 9;
      m_bg_clr    = C'35,40,52';
      m_text_clr  = clrWhite;

      m_buttons[0].name   = "pause_all";    m_buttons[0].label   = "Pause all";        m_buttons[0].action = BTN_PAUSE_ALL;
      m_buttons[1].name   = "resume";       m_buttons[1].label   = "Resume";           m_buttons[1].action = BTN_RESUME;
      m_buttons[2].name   = "safe_mode";    m_buttons[2].label   = "Safe mode";        m_buttons[2].action = BTN_SAFE_MODE;
      m_buttons[3].name   = "close_all";    m_buttons[3].label   = "Close all";        m_buttons[3].action = BTN_CLOSE_ALL;
      m_buttons[4].name   = "reduce_risk";  m_buttons[4].label   = "Reduce risk 50%";  m_buttons[4].action = BTN_REDUCE_RISK_50;
      m_buttons[5].name   = "reload_cfg";   m_buttons[5].label   = "Reload settings";  m_buttons[5].action = BTN_RELOAD_SETTINGS;
      m_buttons[6].name   = "pause_trend";  m_buttons[6].label   = "Pause Trend";      m_buttons[6].action = BTN_PAUSE_TREND;
      m_buttons[7].name   = "pause_break";  m_buttons[7].label   = "Pause Breakout";   m_buttons[7].action = BTN_PAUSE_BREAKOUT;
      m_buttons[8].name   = "pause_range";  m_buttons[8].label   = "Pause Range";      m_buttons[8].action = BTN_PAUSE_RANGE;
      m_buttons[9].name   = "pause_rev";    m_buttons[9].label   = "Pause Reversal";   m_buttons[9].action = BTN_PAUSE_REVERSAL;
   }

   bool Init(long chart_id)
   {
      m_chart_id = chart_id;
      m_inited   = true;
      ChartSetInteger(m_chart_id, CHART_EVENT_MOUSE_MOVE, true);
      ChartSetInteger(m_chart_id, CHART_EVENT_OBJECT_CREATE, false);
      for(int i = 0; i < 10; i++)
      {
         int col = i % m_cols;
         int row = i / m_cols;
         int x = m_x + col * (m_btn_w + m_gap);
         int y = m_y + row * (m_btn_h + m_gap);
         CreateButton(Pfx() + m_buttons[i].name, m_buttons[i].label, x, y);
      }
      CLogger::Instance().Info("ButtonPanel initialized");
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

   bool HandleEvent(const int id, const long &lparam, const double &dparam, const string &sparam, string &action_out)
   {
      if(!m_inited) return false;
      if(id != CHARTEVENT_OBJECT_CLICK) return false;
      if(StringLen(sparam) == 0) return false;
      if(StringFind(sparam, Pfx()) != 0) return false;

      for(int i = 0; i < 10; i++)
      {
         if(sparam == Pfx() + m_buttons[i].name)
         {
            ObjectSetInteger(m_chart_id, sparam, OBJPROP_STATE, false);
            ChartRedraw(m_chart_id);
            action_out = m_buttons[i].name;
            CLogger::Instance().Info("Button clicked: " + m_buttons[i].label);
            return true;
         }
      }
      return false;
   }

   ENUM_BUTTON_ACTION MapAction(const string action_name) const
   {
      for(int i = 0; i < 10; i++)
         if(m_buttons[i].name == action_name)
            return m_buttons[i].action;
      return BTN_NONE;
   }
};

#endif