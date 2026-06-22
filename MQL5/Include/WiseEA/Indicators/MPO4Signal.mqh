#ifndef WISEEA_MPO4SIGNAL_MQH
#define WISEEA_MPO4SIGNAL_MQH

#include "IIndicatorSignal.mqh"
#include "../Core/Logger.mqh"

class CMPO4Signal : public IIndicatorSignal
{
private:
   string m_symbol;
   int    m_rsi_handle;
   int    m_rsi_period;
   int    m_pivot_left;
   int    m_pivot_right;
   int    m_confirm_bars;
   int    m_lookback;
   double m_lo_thresh;
   double m_hi_thresh;
   double m_last_value;
   int    m_last_dir;

   bool PivotLow(const double &h[], const double &l[], int i, int n)
   {
      if(i - n < 0 || i + n >= ArraySize(l)) return false;
      double v = l[i];
      for(int k = 1; k <= n; k++)
      {
         if(l[i - k] <= v) return false;
         if(l[i + k] <= v) return false;
      }
      return true;
   }

   bool PivotHigh(const double &h[], const double &l[], int i, int n)
   {
      if(i - n < 0 || i + n >= ArraySize(h)) return false;
      double v = h[i];
      for(int k = 1; k <= n; k++)
      {
         if(h[i - k] >= v) return false;
         if(h[i + k] >= v) return false;
      }
      return true;
   }

public:
   CMPO4Signal()
   {
      m_symbol = "";
      m_rsi_handle = INVALID_HANDLE;
      m_rsi_period = 14;
      m_pivot_left  = 3;
      m_pivot_right = 3;
      m_confirm_bars = 2;
      m_lookback = 200;
      m_lo_thresh = 0.35;
      m_hi_thresh = 0.65;
      m_last_value = 0.0;
      m_last_dir = 0;
   }

   ~CMPO4Signal() { Deinit(); }

   virtual bool Init(string symbol, const SConfig &cfg)
   {
      m_symbol = symbol;
      m_rsi_period = cfg.rsi_period;
      m_rsi_handle = iRSI(symbol, PERIOD_CURRENT, m_rsi_period, PRICE_CLOSE);
      if(m_rsi_handle == INVALID_HANDLE)
      {
         CLogger::Instance().Error("MPO4 init failed: RSI handle");
         return false;
      }
      return true;
   }

   virtual void Deinit()
   {
      if(m_rsi_handle != INVALID_HANDLE)
      {
         IndicatorRelease(m_rsi_handle);
         m_rsi_handle = INVALID_HANDLE;
      }
   }

   virtual string Name() { return "MPO4"; }
   virtual bool NonRepainting() { return true; }

   virtual double Value()
   {
      m_last_value = 0.5;
      m_last_dir = 0;

      int total = m_lookback + m_pivot_left + m_pivot_right + m_confirm_bars + 5;
      double high[], low[], close[], rsi[];
      ArraySetAsSeries(high, true);
      ArraySetAsSeries(low, true);
      ArraySetAsSeries(close, true);
      ArraySetAsSeries(rsi, true);

      if(CopyHigh(m_symbol, PERIOD_CURRENT, 0, total, high) <= 0) return 0.5;
      if(CopyLow(m_symbol, PERIOD_CURRENT, 0, total, low) <= 0) return 0.5;
      if(CopyClose(m_symbol, PERIOD_CURRENT, 0, total, close) <= 0) return 0.5;
      if(CopyBuffer(m_rsi_handle, 0, 0, total, rsi) <= 0) return 0.5;

      int size = ArraySize(high);
      int lastBullIdx = -1, lastBearIdx = -1;
      double lastBullStrength = 0.0, lastBearStrength = 0.0;

      for(int i = m_confirm_bars; i < size - m_pivot_right - 1; i++)
      {
         if(i - m_confirm_bars < m_pivot_left) continue;
         if(PivotLow(high, low, i, m_pivot_left))
         {
            int j = i - m_confirm_bars;
            if(j < m_pivot_left) continue;
            if(PivotLow(high, low, j, m_pivot_left))
            {
               if(low[i] < low[j] && rsi[i] > rsi[j])
               {
                  double priceDrop = (low[j] - low[i]) / (low[j] + 1e-9);
                  double rsiRise   = (rsi[i] - rsi[j]);
                  double strength = MathMin(1.0, priceDrop * 50.0 + rsiRise / 30.0);
                  if(strength > lastBullStrength)
                  {
                     lastBullStrength = strength;
                     lastBullIdx = i;
                  }
               }
            }
         }
         if(PivotHigh(high, low, i, m_pivot_left))
         {
            int j = i - m_confirm_bars;
            if(j < m_pivot_left) continue;
            if(PivotHigh(high, low, j, m_pivot_left))
            {
               if(high[i] > high[j] && rsi[i] < rsi[j])
               {
                  double priceRise = (high[i] - high[j]) / (high[j] + 1e-9);
                  double rsiDrop   = (rsi[j] - rsi[i]);
                  double strength = MathMin(1.0, priceRise * 50.0 + rsiDrop / 30.0);
                  if(strength > lastBearStrength)
                  {
                     lastBearStrength = strength;
                     lastBearIdx = i;
                  }
               }
            }
         }
      }

      double bullFresh = (lastBullIdx >= 0) ? MathMax(0.0, 1.0 - (double)lastBullIdx / 30.0) : 0.0;
      double bearFresh = (lastBearIdx >= 0) ? MathMax(0.0, 1.0 - (double)lastBearIdx / 30.0) : 0.0;

      double bullScore = lastBullStrength * bullFresh;
      double bearScore = lastBearStrength * bearFresh;

      if(bullScore <= 0.0 && bearScore <= 0.0)
      {
         m_last_value = 0.5;
         return 0.5;
      }

      if(bullScore > bearScore)
      {
         m_last_dir = 1;
         m_last_value = 0.5 + 0.5 * bullScore;
      }
      else
      {
         m_last_dir = -1;
         m_last_value = 0.5 - 0.5 * bearScore;
      }
      return m_last_value;
   }

   virtual bool IsBuy()  { if(m_last_value == 0.0) Value(); return (m_last_dir == 1 && m_last_value >= m_hi_thresh); }
   virtual bool IsSell() { if(m_last_value == 0.0) Value(); return (m_last_dir == -1 && m_last_value <= m_lo_thresh); }
};

#endif