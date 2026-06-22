#ifndef WISEEA_CONFIG_MQH
#define WISEEA_CONFIG_MQH

#include "Types.mqh"
#include "Utils.mqh"

struct SConfig
{
   double   risk_percent;
   double   max_daily_loss_pct;
   double   max_weekly_loss_pct;
   double   max_account_drawdown_pct;
   int      max_open_trades;
   int      max_trades_per_symbol;
   int      max_trades_per_strategy;
   double   max_total_lot;
   double   max_spread_points;
   double   min_free_margin_pct;

   double   signal_w;
   double   regime_w;
   double   health_w;
   double   exec_w;
   double   risk_w;

   double   full_risk_threshold;
   double   normal_threshold;
   double   reduced_threshold;
   double   watch_threshold;

   int      atr_period;
   double   adx_threshold;
   int      ema_fast;
   int      ema_slow;
   int      rsi_period;

   bool     use_session_filter;
   int      session_start_hour;
   int      session_end_hour;

   void Defaults()
   {
      risk_percent              = 0.5;
      max_daily_loss_pct        = 3.0;
      max_weekly_loss_pct       = 6.0;
      max_account_drawdown_pct  = 15.0;
      max_open_trades           = 5;
      max_trades_per_symbol     = 1;
      max_trades_per_strategy   = 2;
      max_total_lot             = 2.0;
      max_spread_points         = 30.0;
      min_free_margin_pct       = 30.0;

      signal_w = 0.30;
      regime_w = 0.25;
      health_w = 0.20;
      exec_w   = 0.15;
      risk_w   = 0.10;

      full_risk_threshold = 85.0;
      normal_threshold    = 75.0;
      reduced_threshold   = 65.0;
      watch_threshold     = 50.0;

      atr_period     = 14;
      adx_threshold  = 25.0;
      ema_fast       = 20;
      ema_slow       = 50;
      rsi_period     = 14;

      use_session_filter  = true;
      session_start_hour  = 7;
      session_end_hour    = 20;
   }

   bool Load()
   {
      Defaults();
      int h = FileOpen("WiseEA\\config.csv", FILE_READ|FILE_CSV|FILE_ANSI, ',');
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
         Apply(parts[0], parts[1]);
      }
      FileClose(h);
      return true;
   }

   void Apply(const string key, const string val)
   {
      double d = StringToDouble(val);
      int i = (int)StringToInteger(val);
      if(key == "risk_percent")              risk_percent = d;
      else if(key == "max_daily_loss_pct")   max_daily_loss_pct = d;
      else if(key == "max_weekly_loss_pct")  max_weekly_loss_pct = d;
      else if(key == "max_account_drawdown_pct") max_account_drawdown_pct = d;
      else if(key == "max_open_trades")      max_open_trades = i;
      else if(key == "max_trades_per_symbol") max_trades_per_symbol = i;
      else if(key == "max_trades_per_strategy") max_trades_per_strategy = i;
      else if(key == "max_total_lot")        max_total_lot = d;
      else if(key == "max_spread_points")    max_spread_points = d;
      else if(key == "min_free_margin_pct")  min_free_margin_pct = d;
      else if(key == "signal_w")             signal_w = d;
      else if(key == "regime_w")             regime_w = d;
      else if(key == "health_w")             health_w = d;
      else if(key == "exec_w")               exec_w = d;
      else if(key == "risk_w")               risk_w = d;
      else if(key == "full_risk_threshold")  full_risk_threshold = d;
      else if(key == "normal_threshold")     normal_threshold = d;
      else if(key == "reduced_threshold")    reduced_threshold = d;
      else if(key == "watch_threshold")      watch_threshold = d;
      else if(key == "atr_period")           atr_period = i;
      else if(key == "adx_threshold")        adx_threshold = d;
      else if(key == "ema_fast")             ema_fast = i;
      else if(key == "ema_slow")             ema_slow = i;
      else if(key == "rsi_period")           rsi_period = i;
      else if(key == "use_session_filter")   use_session_filter = (i != 0);
      else if(key == "session_start_hour")   session_start_hour = i;
      else if(key == "session_end_hour")     session_end_hour = i;
   }
};

#endif