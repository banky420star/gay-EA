#ifndef WISEEA_MARKETSTATEENGINE_MQH
#define WISEEA_MARKETSTATEENGINE_MQH

#include <WiseEA/Core/Types.mqh>
#include <WiseEA/Core/Config.mqh>
#include <WiseEA/Core/Logger.mqh>
#include "TrendState.mqh"
#include "RangeState.mqh"
#include "VolatilityState.mqh"

class CMarketStateEngine
{
private:
   string             m_symbol;
   bool               m_inited;
   CTrendState        m_trend;
   CRangeState        m_range;
   CVolatilityState   m_vol;

   double ClosePrice(const string symbol, int shift)
   {
      double c[];
      ArraySetAsSeries(c, true);
      if(CopyClose(symbol, PERIOD_CURRENT, shift, 1, c) < 1) return 0.0;
      return c[0];
   }

   double HighPrice(const string symbol, int shift)
   {
      double h[];
      ArraySetAsSeries(h, true);
      if(CopyHigh(symbol, PERIOD_CURRENT, shift, 1, h) < 1) return 0.0;
      return h[0];
   }

   double LowPrice(const string symbol, int shift)
   {
      double l[];
      ArraySetAsSeries(l, true);
      if(CopyLow(symbol, PERIOD_CURRENT, shift, 1, l) < 1) return 0.0;
      return l[0];
   }

   double TickVolume(const string symbol, int shift)
   {
      long v[];
      ArraySetAsSeries(v, true);
      if(CopyTickVolume(symbol, PERIOD_CURRENT, shift, 1, v) < 1) return 0.0;
      return (double)v[0];
   }

   bool InSession(const SConfig &cfg)
   {
      if(!cfg.use_session_filter) return true;
      MqlDateTime dt;
      TimeToStruct(TimeCurrent(), dt);
      if(cfg.session_start_hour <= cfg.session_end_hour)
         return (dt.hour >= cfg.session_start_hour && dt.hour < cfg.session_end_hour);
      return (dt.hour >= cfg.session_start_hour || dt.hour < cfg.session_end_hour);
   }

   double SessionVWAP(const string symbol, const SConfig &cfg)
   {
      MqlDateTime dt;
      TimeToStruct(TimeCurrent(), dt);
      datetime now = TimeCurrent();
      datetime sessionStart;
      MqlDateTime ds = dt;
      ds.hour = cfg.session_start_hour;
      ds.min = 0;
      ds.sec = 0;
      sessionStart = StructToTime(ds);
      if(now < sessionStart) sessionStart = now - 86400;

      double m1Open[], m1High[], m1Low[], m1Close[];
      long m1Vol[];
      ArraySetAsSeries(m1Open, true);
      ArraySetAsSeries(m1High, true);
      ArraySetAsSeries(m1Low, true);
      ArraySetAsSeries(m1Close, true);
      ArraySetAsSeries(m1Vol, true);

      int barsAvail = Bars(symbol, PERIOD_M1);
      if(barsAvail <= 0) return 0.0;
      int cap = MathMin(barsAvail, 1440);
      if(CopyOpen(symbol, PERIOD_M1, 0, cap, m1Open) < cap) return 0.0;
      if(CopyHigh(symbol, PERIOD_M1, 0, cap, m1High) < cap) return 0.0;
      if(CopyLow(symbol, PERIOD_M1, 0, cap, m1Low) < cap) return 0.0;
      if(CopyClose(symbol, PERIOD_M1, 0, cap, m1Close) < cap) return 0.0;
      if(CopyTickVolume(symbol, PERIOD_M1, 0, cap, m1Vol) < cap) return 0.0;

      double cumPV = 0.0;
      double cumV = 0.0;
      for(int i = 0; i < cap; i++)
      {
         datetime bt = iTime(symbol, PERIOD_M1, i);
         if(bt == 0) continue;
         if(bt < sessionStart) break;
         double typ = (m1High[i] + m1Low[i] + m1Close[i]) / 3.0;
         double v = (double)m1Vol[i];
         if(v <= 0.0) v = 1.0;
         cumPV += typ * v;
         cumV += v;
      }
      if(cumV <= 0.0) return 0.0;
      return cumPV / cumV;
   }

   double RecentHighDistance(const string symbol, int lookback, double price)
   {
      double h[];
      ArraySetAsSeries(h, true);
      if(CopyHigh(symbol, PERIOD_CURRENT, 0, lookback, h) < lookback) return 0.0;
      double mx = h[0];
      for(int i = 1; i < lookback; i++) if(h[i] > mx) mx = h[i];
      double point = SymbolInfoDouble(symbol, SYMBOL_POINT);
      if(point <= 0.0 || mx <= 0.0) return 0.0;
      return (mx - price) / point;
   }

   double RecentLowDistance(const string symbol, int lookback, double price)
   {
      double l[];
      ArraySetAsSeries(l, true);
      if(CopyLow(symbol, PERIOD_CURRENT, 0, lookback, l) < lookback) return 0.0;
      double mn = l[0];
      for(int i = 1; i < lookback; i++) if(l[i] < mn) mn = l[i];
      double point = SymbolInfoDouble(symbol, SYMBOL_POINT);
      if(point <= 0.0 || mn <= 0.0) return 0.0;
      return (price - mn) / point;
   }

   double BodyToRangeRatio(const string symbol, int shift)
   {
      double o[], h[], l[], c[];
      ArraySetAsSeries(o, true);
      ArraySetAsSeries(h, true);
      ArraySetAsSeries(l, true);
      ArraySetAsSeries(c, true);
      if(CopyOpen(symbol, PERIOD_CURRENT, shift, 1, o) < 1) return 0.0;
      if(CopyHigh(symbol, PERIOD_CURRENT, shift, 1, h) < 1) return 0.0;
      if(CopyLow(symbol, PERIOD_CURRENT, shift, 1, l) < 1) return 0.0;
      if(CopyClose(symbol, PERIOD_CURRENT, shift, 1, c) < 1) return 0.0;
      double range = h[0] - l[0];
      if(range <= 0.0) return 0.0;
      double body = MathAbs(c[0] - o[0]);
      return body / range;
   }

   double WickRatio(const string symbol, int shift)
   {
      double o[], h[], l[], c[];
      ArraySetAsSeries(o, true);
      ArraySetAsSeries(h, true);
      ArraySetAsSeries(l, true);
      ArraySetAsSeries(c, true);
      if(CopyOpen(symbol, PERIOD_CURRENT, shift, 1, o) < 1) return 0.0;
      if(CopyHigh(symbol, PERIOD_CURRENT, shift, 1, h) < 1) return 0.0;
      if(CopyLow(symbol, PERIOD_CURRENT, shift, 1, l) < 1) return 0.0;
      if(CopyClose(symbol, PERIOD_CURRENT, shift, 1, c) < 1) return 0.0;
      double range = h[0] - l[0];
      if(range <= 0.0) return 0.0;
      double upper = h[0] - MathMax(o[0], c[0]);
      double lower = MathMin(o[0], c[0]) - l[0];
      return (upper + lower) / range;
   }

   double TickVolumeChange(const string symbol, int lookback)
   {
      long v[];
      ArraySetAsSeries(v, true);
      int need = 2 * lookback;
      if(CopyTickVolume(symbol, PERIOD_CURRENT, 0, need, v) < need) return 0.0;
      double recent = 0.0;
      for(int i = 0; i < lookback; i++) recent += (double)v[i];
      recent /= lookback;
      double past = 0.0;
      for(int i = lookback; i < 2 * lookback; i++) past += (double)v[i];
      past /= lookback;
      if(past <= 0.0) return 0.0;
      return (recent - past) / past;
   }

public:
   CMarketStateEngine()
   {
      m_symbol = "";
      m_inited = false;
   }

   bool Init(const string symbol, const SConfig &cfg)
   {
      m_symbol = symbol;
      if(!m_trend.Init(symbol, cfg)) { CLogger::Instance().Error("MSE: trend init failed"); return false; }
      if(!m_range.Init(symbol, cfg)) { CLogger::Instance().Error("MSE: range init failed"); return false; }
      if(!m_vol.Init(symbol, cfg))   { CLogger::Instance().Error("MSE: vol init failed");   return false; }
      m_inited = true;
      CLogger::Instance().Info("MSE: init ok " + symbol);
      return true;
   }

   void Deinit()
   {
      m_trend.Deinit();
      m_range.Deinit();
      m_vol.Deinit();
      m_inited = false;
   }

   ENUM_MARKET_STATE Detect(const string symbol, const SConfig &cfg)
   {
      if(!m_inited || m_symbol != symbol)
      {
         if(!Init(symbol, cfg)) return STATE_DEAD_MARKET;
      }

      m_trend.Strength(symbol, cfg);
      m_range.IsActive(symbol, cfg);
      m_vol.Update(symbol, cfg);

      double price = SymbolInfoDouble(symbol, SYMBOL_BID);
      if(price <= 0.0) price = ClosePrice(symbol, 0);
      if(price <= 0.0) return STATE_DEAD_MARKET;

      double vwap = SessionVWAP(symbol, cfg);
      double vwapDist = 0.0;
      double point = SymbolInfoDouble(symbol, SYMBOL_POINT);
      if(point <= 0.0) point = 0.00001;
      if(vwap > 0.0) vwapDist = MathAbs(price - vwap) / point;

      double hiDist = RecentHighDistance(symbol, 50, price);
      double loDist = RecentLowDistance(symbol, 50, price);
      double nearEdge = MathMin(hiDist, loDist);

      double wick0 = WickRatio(symbol, 0);
      double wick1 = WickRatio(symbol, 1);
      double body0 = BodyToRangeRatio(symbol, 0);
      double volChg = TickVolumeChange(symbol, 10);

      bool sessionOk = InSession(cfg);
      double spreadPts = (double)SymbolInfoInteger(symbol, SYMBOL_SPREAD);
      bool spreadHigh = (cfg.max_spread_points > 0.0 && spreadPts > cfg.max_spread_points);
      bool atrAbnormal = (m_vol.AtrPct() >= 95.0);
      if(spreadHigh || atrAbnormal || !sessionOk)
      {
         CLogger::Instance().Warn("MSE: unsafe vol spreadPts=" + DoubleToString(spreadPts, 1) +
                                  " atrPct=" + DoubleToString(m_vol.AtrPct(), 1) +
                                  " spreadPct=" + DoubleToString(m_vol.SpreadPct(), 1));
         return STATE_UNSAFE_VOLATILITY;
      }

      bool bigWick = (wick0 >= 0.5 && wick1 >= 0.4);
      bool sweep = (nearEdge <= 30.0 && volChg >= 0.5);
      if(bigWick && sweep)
      {
         return STATE_REVERSAL_ZONE;
      }

      bool bandCompressed = (m_vol.BandWidthPct() <= 20.0);
      bool atrRising = (m_vol.AtrPct() >= 65.0);
      if(bandCompressed && atrRising)
      {
         return STATE_BREAKOUT_EXPANSION;
      }

      bool adxHigh = (m_trend.LastAdx() >= cfg.adx_threshold);
      bool slopeStrong = (MathAbs(m_trend.LastSlopeFast()) + MathAbs(m_trend.LastSlopeSlow()) > 0.0);
      bool atrStable = (m_vol.AtrPct() >= 30.0 && m_vol.AtrPct() <= 85.0);
      double trendStrength = m_trend.LastStrength();
      if(adxHigh && slopeStrong && trendStrength >= 0.5 && atrStable)
      {
         return STATE_TREND;
      }

      bool adxWeak = (m_trend.LastAdx() < cfg.adx_threshold);
      bool nearRangeEdge = (MathAbs(m_range.LastEdge()) >= 0.7);
      if(adxWeak && nearRangeEdge)
      {
         return STATE_RANGE;
      }

      if(vwapDist > 0.0 && volChg < -0.3 && wick0 < 0.3 && body0 < 0.3)
      {
         return STATE_DEAD_MARKET;
      }

      return STATE_DEAD_MARKET;
   }

   string StateName(ENUM_MARKET_STATE s)
   {
      switch(s)
      {
         case STATE_TREND:                return "TREND";
         case STATE_RANGE:                return "RANGE";
         case STATE_BREAKOUT_EXPANSION:   return "BREAKOUT_EXPANSION";
         case STATE_REVERSAL_ZONE:        return "REVERSAL_ZONE";
         case STATE_DEAD_MARKET:          return "DEAD_MARKET";
         case STATE_UNSAFE_VOLATILITY:    return "UNSAFE_VOLATILITY";
      }
      return "UNKNOWN";
   }

   CTrendState*      Trend() { return GetPointer(m_trend); }
   CRangeState*      Range() { return GetPointer(m_range); }
   CVolatilityState* Vol()   { return GetPointer(m_vol); }
};

#endif