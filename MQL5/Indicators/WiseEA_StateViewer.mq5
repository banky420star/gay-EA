#property strict
#property version   "1.00"
#property copyright "WiseEA"
#property link      ""
#property description "WiseEA State Viewer - DRAW_COLOR_CANDLES regime visualization"

#property indicator_separate_window
#property indicator_buffers 5
#property indicator_plots   1

#property indicator_type1   DRAW_COLOR_CANDLES
#property indicator_color1  clrLime,clrGray,clrOrange,clrMagenta,clrDimGray,clrRed
#property indicator_width1  1
#property indicator_label1  "WiseEA State"

#include <WiseEA/Core/Types.mqh>
#include <WiseEA/Core/Config.mqh>
#include <WiseEA/Core/Logger.mqh>
#include <WiseEA/Market/MarketStateEngine.mqh>

#define WSV_LABEL_NAME    "WiseEA_StateViewer_Label"
#define WSV_ZONE_PREFIX   "WiseEA_StateViewer_Zone_"
#define WSV_BLOCK_PREFIX  "WiseEA_StateViewer_Block_"

double   g_openBuf[];
double   g_highBuf[];
double   g_lowBuf[];
double   g_closeBuf[];
double   g_colorBuf[];

SConfig            g_cfg;
CMarketStateEngine g_engine;
bool               g_engineInited = false;
string             g_symbol       = "";
ENUM_MARKET_STATE  g_lastLabeled  = STATE_DEAD_MARKET;
int                g_zoneCount    = 0;
int                g_blockCount   = 0;
ENUM_MARKET_STATE  g_zoneState    = STATE_DEAD_MARKET;
datetime           g_zoneStart    = 0;
double             g_zoneHigh     = 0.0;
double             g_zoneLow      = 0.0;

int StateToColorIndex(ENUM_MARKET_STATE s)
{
   switch(s)
   {
      case STATE_TREND:                return 0;
      case STATE_RANGE:                return 1;
      case STATE_BREAKOUT_EXPANSION:   return 2;
      case STATE_REVERSAL_ZONE:        return 3;
      case STATE_DEAD_MARKET:          return 4;
      case STATE_UNSAFE_VOLATILITY:    return 5;
   }
   return 4;
}

string StateShortName(ENUM_MARKET_STATE s)
{
   switch(s)
   {
      case STATE_TREND:                return "TREND";
      case STATE_RANGE:                return "RANGE";
      case STATE_BREAKOUT_EXPANSION:   return "BREAKOUT";
      case STATE_REVERSAL_ZONE:        return "REVERSAL";
      case STATE_DEAD_MARKET:          return "DEAD";
      case STATE_UNSAFE_VOLATILITY:    return "UNSAFE";
   }
   return "UNKNOWN";
}

void ApplyColorArray()
{
   PlotIndexSetInteger(0, PLOT_COLOR_NUM_COLORS, 6);
   PlotIndexSetInteger(0, PLOT_COLOR_COLORS, 0, clrLime);
   PlotIndexSetInteger(0, PLOT_COLOR_COLORS, 1, clrGray);
   PlotIndexSetInteger(0, PLOT_COLOR_COLORS, 2, clrOrange);
   PlotIndexSetInteger(0, PLOT_COLOR_COLORS, 3, clrMagenta);
   PlotIndexSetInteger(0, PLOT_COLOR_COLORS, 4, clrDimGray);
   PlotIndexSetInteger(0, PLOT_COLOR_COLORS, 5, clrRed);
   PlotIndexSetInteger(0, PLOT_DRAW_TYPE, DRAW_COLOR_CANDLES);
   PlotIndexSetInteger(0, PLOT_LINE_WIDTH, 1);
}

void UpdateLabel(ENUM_MARKET_STATE s)
{
   long chartId = ChartID();
   string name = WSV_LABEL_NAME;
   color c = (color)0;
   switch(StateToColorIndex(s))
   {
      case 0: c = clrLime;     break;
      case 1: c = clrGray;     break;
      case 2: c = clrOrange;   break;
      case 3: c = clrMagenta;  break;
      case 4: c = clrDimGray;  break;
      case 5: c = clrRed;      break;
   }

   if(ObjectFind(chartId, name) < 0)
   {
      ObjectCreate(chartId, name, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(chartId, name, OBJPROP_CORNER, CORNER_RIGHT_UPPER);
      ObjectSetInteger(chartId, name, OBJPROP_ANCHOR, ANCHOR_RIGHT_UPPER);
      ObjectSetInteger(chartId, name, OBJPROP_XDISTANCE, 10);
      ObjectSetInteger(chartId, name, OBJPROP_YDISTANCE, 16);
      ObjectSetInteger(chartId, name, OBJPROP_FONTSIZE, 10);
      ObjectSetInteger(chartId, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(chartId, name, OBJPROP_HIDDEN, true);
   }
   string txt = "WiseEA: " + StateShortName(s);
   ObjectSetString(chartId, name, OBJPROP_TEXT, txt);
   ObjectSetInteger(chartId, name, OBJPROP_COLOR, c);
}

void CloseActiveZone(datetime endTime, double endHigh, double endLow)
{
   if(g_zoneStart == 0) return;
   long chartId = ChartID();
   string name = WSV_ZONE_PREFIX + IntegerToString(g_zoneCount);
   if(ObjectFind(chartId, name) < 0)
   {
      ObjectCreate(chartId, name, OBJ_RECTANGLE, 0, g_zoneStart, g_zoneHigh, endTime, endLow);
      color zc = clrSilver;
      switch(StateToColorIndex(g_zoneState))
      {
         case 0: zc = clrLime;    break;
         case 1: zc = clrGray;    break;
         case 2: zc = clrOrange;  break;
         case 3: zc = clrMagenta; break;
         case 4: zc = clrDimGray; break;
         case 5: zc = clrRed;     break;
      }
      ObjectSetInteger(chartId, name, OBJPROP_COLOR, zc);
      ObjectSetInteger(chartId, name, OBJPROP_FILL, false);
      ObjectSetInteger(chartId, name, OBJPROP_BACK, true);
      ObjectSetInteger(chartId, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(chartId, name, OBJPROP_HIDDEN, true);
   }
   else
   {
      ObjectSetInteger(chartId, name, OBJPROP_TIME, 1, endTime);
      ObjectSetDouble(chartId, name, OBJPROP_PRICE, 1, endLow);
   }
   g_zoneCount++;
   g_zoneStart = 0;
}

void StartZone(ENUM_MARKET_STATE s, datetime t, double h, double l)
{
   g_zoneState = s;
   g_zoneStart = t;
   g_zoneHigh  = h;
   g_zoneLow   = l;
}

void DrawBlockMarker(datetime t, double price)
{
   long chartId = ChartID();
   string name = WSV_BLOCK_PREFIX + IntegerToString(g_blockCount);
   if(ObjectFind(chartId, name) >= 0) return;
   if(ObjectCreate(chartId, name, OBJ_ARROW, 0, t, price))
   {
      ObjectSetInteger(chartId, name, OBJPROP_ARROWCODE, 234);
      ObjectSetInteger(chartId, name, OBJPROP_COLOR, clrRed);
      ObjectSetInteger(chartId, name, OBJPROP_WIDTH, 2);
      ObjectSetInteger(chartId, name, OBJPROP_ANCHOR, ANCHOR_TOP);
      ObjectSetInteger(chartId, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(chartId, name, OBJPROP_HIDDEN, true);
   }
   g_blockCount++;
}

void DeleteAllObjects()
{
   long chartId = ChartID();
   ObjectsDeleteAll(chartId, WSV_LABEL_NAME);
   int total = ObjectsTotal(chartId, 0, -1);
   for(int i = total - 1; i >= 0; i--)
   {
      string n = ObjectName(chartId, i, 0, -1);
      if(StringFind(n, WSV_ZONE_PREFIX) == 0 || StringFind(n, WSV_BLOCK_PREFIX) == 0)
         ObjectDelete(chartId, n);
   }
}

int OnInit()
{
   g_symbol = _Symbol;
   IndicatorSetString(INDICATOR_SHORTNAME, "WiseEA State Viewer");
   IndicatorSetInteger(INDICATOR_DIGITS, _Digits);

   SetIndexBuffer(0, g_openBuf,  INDICATOR_DATA);
   SetIndexBuffer(1, g_highBuf,  INDICATOR_DATA);
   SetIndexBuffer(2, g_lowBuf,   INDICATOR_DATA);
   SetIndexBuffer(3, g_closeBuf, INDICATOR_DATA);
   SetIndexBuffer(4, g_colorBuf, INDICATOR_COLOR_INDEX);
   ArraySetAsSeries(g_openBuf,  false);
   ArraySetAsSeries(g_highBuf,  false);
   ArraySetAsSeries(g_lowBuf,   false);
   ArraySetAsSeries(g_closeBuf, false);
   ArraySetAsSeries(g_colorBuf, false);

   PlotIndexSetDouble(0, PLOT_EMPTY_VALUE, 0.0);
   ApplyColorArray();

   g_cfg.Default();

   g_engineInited = false;
   if(ChartPeriod(0) != 0)
   {
      if(g_engine.Init(g_symbol, g_cfg))
         g_engineInited = true;
      else
         Print("WiseEA State Viewer: engine init failed for ", g_symbol);
   }

   g_lastLabeled = STATE_DEAD_MARKET;
   g_zoneCount   = 0;
   g_blockCount  = 0;
   g_zoneStart   = 0;
   return(INIT_SUCCEEDED);
}

void OnDeinit(const int reason)
{
   DeleteAllObjects();
   if(g_engineInited)
   {
      g_engine.Deinit();
      g_engineInited = false;
   }
}

int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
{
   if(rates_total <= 0) return(0);

   if(!g_engineInited)
   {
      if(ChartPeriod(0) != 0)
      {
         if(g_engine.Init(g_symbol, g_cfg))
            g_engineInited = true;
         else
            return(rates_total);
      }
      else
      {
         return(rates_total);
      }
   }

   ENUM_MARKET_STATE sNow = g_engine.Detect(g_symbol, g_cfg);

   int begin = (prev_calculated <= 0) ? 0 : prev_calculated - 1;
   if(begin >= rates_total) begin = rates_total - 1;

   int fillStart = begin;
   if(prev_calculated <= 0) fillStart = 0;

   for(int i = fillStart; i < rates_total; i++)
   {
      g_openBuf[i]  = open[i];
      g_highBuf[i]  = high[i];
      g_lowBuf[i]   = low[i];
      g_closeBuf[i] = close[i];

      if(i < rates_total - 1)
         g_colorBuf[i] = (double)StateToColorIndex(STATE_DEAD_MARKET);
      else
         g_colorBuf[i] = (double)StateToColorIndex(sNow);
   }

   int lastIdx = rates_total - 1;
   datetime lastTime = time[lastIdx];
   double   lastHigh = high[lastIdx];
   double   lastLow  = low[lastIdx];

   if(sNow != g_lastLabeled)
   {
      if(g_zoneStart != 0)
         CloseActiveZone(lastTime, lastHigh, lastLow);

      StartZone(sNow, lastTime, lastHigh, lastLow);

      if(sNow == STATE_UNSAFE_VOLATILITY)
         DrawBlockMarker(lastTime, lastHigh);

      g_lastLabeled = sNow;
   }
   else
   {
      if(g_zoneStart != 0)
      {
         if(lastHigh > g_zoneHigh) g_zoneHigh = lastHigh;
         if(lastLow  < g_zoneLow)  g_zoneLow  = lastLow;
         CloseActiveZone(lastTime, g_zoneHigh, g_zoneLow);
         StartZone(sNow, lastTime, lastHigh, lastLow);
      }
   }

   UpdateLabel(sNow);

   return(rates_total);
}