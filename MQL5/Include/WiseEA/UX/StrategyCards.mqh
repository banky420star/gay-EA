#ifndef WISEEA_STRATEGYCARDS_MQH
#define WISEEA_STRATEGYCARDS_MQH

#include "../Core/Types.mqh"
#include "../Core/Logger.mqh"

class CStrategyCards
{
private:
   long   m_chart_id;
   bool   m_inited;
   int    m_x;
   int    m_y;
   int    m_card_h;
   int    m_card_w;
   int    m_gap;
   int    m_font_size;
   int    m_label_w;
   color  m_panel_clr;
   color  m_text_clr;
   color  m_value_clr;
   color  m_title_clr;

   string m_ids[5];
   string m_titles[5];

   string Pfx() const { return "WiseEA_CARD_"; }

   string CardName(const string id) const { return Pfx() + id; }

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

   string StatusStr(ENUM_STRATEGY_STATUS s) const
   {
      switch(s)
      {
         case STRATEGY_ACTIVE:      return "ACTIVE";
         case STRATEGY_REDUCED:     return "REDUCED";
         case STRATEGY_PAUSED:      return "PAUSED";
         case STRATEGY_QUARANTINED: return "QUARANTINED";
      }
      return "?";
   }

   color StatusColor(ENUM_STRATEGY_STATUS s) const
   {
      switch(s)
      {
         case STRATEGY_ACTIVE:      return clrLime;
         case STRATEGY_REDUCED:     return clrYellow;
         case STRATEGY_PAUSED:      return clrOrange;
         case STRATEGY_QUARANTINED: return clrRed;
      }
      return clrSilver;
   }

   void RenderCard(int index, int x, int y)
   {
      string id = m_ids[index];
      string pfx = CardName(id);
      CreatePanel(pfx + "_panel", x, y, m_card_w, m_card_h, m_panel_clr);
      CreateLabel(pfx + "_title", x + 8, y + 3, m_titles[index], m_title_clr, m_font_size);
      int col1 = x + 8;
      int col1v = x + 8 + m_label_w;
      int col2 = x + 8 + (m_card_w / 2);
      int col2v = col2 + m_label_w;
      int rh = 14;
      CreateLabel(pfx + "lbl_status",   col1, y + 18, "Status:",     m_text_clr, m_font_size);
      CreateLabel(pfx +     "status",   col1v, y + 18, "-",          m_value_clr, m_font_size);
      CreateLabel(pfx + "lbl_risk",     col1, y + 18 + rh, "Risk mult:",  m_text_clr, m_font_size);
      CreateLabel(pfx +     "risk",     col1v, y + 18 + rh, "-",      m_value_clr, m_font_size);
      CreateLabel(pfx + "lbl_trades",   col1, y + 18 + 2*rh, "Trades 20:", m_text_clr, m_font_size);
      CreateLabel(pfx +     "trades",   col1v, y + 18 + 2*rh, "-",    m_value_clr, m_font_size);
      CreateLabel(pfx + "lbl_win",      col2, y + 18, "Winrate:",     m_text_clr, m_font_size);
      CreateLabel(pfx +     "win",      col2v, y + 18, "-",           m_value_clr, m_font_size);
      CreateLabel(pfx + "lbl_exp",      col2, y + 18 + rh, "Expectancy:", m_text_clr, m_font_size);
      CreateLabel(pfx +     "exp",      col2v, y + 18 + rh, "-",      m_value_clr, m_font_size);
      CreateLabel(pfx + "lbl_dd",       col2, y + 18 + 2*rh, "Drawdown:",   m_text_clr, m_font_size);
      CreateLabel(pfx +     "dd",       col2v, y + 18 + 2*rh, "-",    m_value_clr, m_font_size);
      CreateLabel(pfx + "lbl_action",   col1, y + 18 + 3*rh, "Last action:", m_text_clr, m_font_size);
      CreateLabel(pfx +     "action",   col1v, y + 18 + 3*rh, "-",    m_value_clr, m_font_size);
   }

public:
   CStrategyCards()
   {
      m_chart_id  = 0;
      m_inited    = false;
      m_x         = 10;
      m_y         = 390;
      m_card_h    = 92;
      m_card_w    = 340;
      m_gap       = 6;
      m_font_size = 9;
      m_label_w   = 90;
      m_panel_clr = C'22,24,32';
      m_text_clr  = clrSilver;
      m_value_clr = clrWhite;
      m_title_clr = clrAqua;

      m_ids[0]    = STRAT_TREND_PULLBACK;       m_titles[0] = "Trend Pullback";
      m_ids[1]    = STRAT_BREAKOUT_EXPANSION;   m_titles[1] = "Breakout Expansion";
      m_ids[2]    = STRAT_RANGE_REVERSION;      m_titles[2] = "Range Reversion";
      m_ids[3]    = STRAT_DIVERGENCE_REVERSAL;  m_titles[3] = "Divergence Reversal";
      m_ids[4]    = STRAT_VOL_PROTECTION;       m_titles[4] = "Vol Protection";
   }

   bool Init(long chart_id)
   {
      m_chart_id = chart_id;
      m_inited   = true;
      for(int i = 0; i < 5; i++)
         RenderCard(i, m_x, m_y + i * (m_card_h + m_gap));
      CLogger::Instance().Info("StrategyCards initialized");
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

   void Update(const string strategy_id, const StrategyHealthStats &health, const double risk_mult, const string last_action)
   {
      if(!m_inited) return;
      int idx = -1;
      for(int i = 0; i < 5; i++) if(m_ids[i] == strategy_id) { idx = i; break; }
      if(idx < 0) return;
      string pfx = CardName(m_ids[idx]);
      ObjectSetString(m_chart_id, pfx + "status", OBJPROP_TEXT, StatusStr(health.status));
      ObjectSetInteger(m_chart_id, pfx + "status", OBJPROP_COLOR, StatusColor(health.status));
      ObjectSetString(m_chart_id, pfx + "risk",   OBJPROP_TEXT, DoubleToString(risk_mult, 2) + "x");
      ObjectSetString(m_chart_id, pfx + "trades", OBJPROP_TEXT, IntegerToString(health.trades_20));
      ObjectSetString(m_chart_id, pfx + "win",    OBJPROP_TEXT, DoubleToString(health.winrate_20 * 100.0, 1) + "%");
      ObjectSetString(m_chart_id, pfx + "exp",    OBJPROP_TEXT, DoubleToString(health.expectancy_20, 3) + "R");
      ObjectSetString(m_chart_id, pfx + "dd",     OBJPROP_TEXT, DoubleToString(health.drawdown_20 * 100.0, 1) + "%");
      ObjectSetString(m_chart_id, pfx + "action", OBJPROP_TEXT, last_action);
   }
};

#endif