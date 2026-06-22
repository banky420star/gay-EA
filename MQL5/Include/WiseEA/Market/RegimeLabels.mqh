#ifndef WISEEA_REGIMELABELS_MQH
#define WISEEA_REGIMELABELS_MQH

#include <WiseEA/Core/Types.mqh>
#include <WiseEA/Core/Logger.mqh>

class CRegimeLabels
{
private:
   string m_symbol;

   bool SimulateForward(double entry, double sl, double tp, ENUM_WISE_DIRECTION dir,
                        int bars_forward, int &tpBar, int &slBar)
   {
      tpBar = -1;
      slBar = -1;
      if(dir == WISE_NONE) return false;
      if(bars_forward <= 0) return false;
      int barsAvail = Bars(m_symbol, PERIOD_CURRENT);
      if(barsAvail < bars_forward + 1) return false;

      double h[], l[];
      ArraySetAsSeries(h, true);
      ArraySetAsSeries(l, true);
      if(CopyHigh(m_symbol, PERIOD_CURRENT, 0, bars_forward + 1, h) < bars_forward + 1) return false;
      if(CopyLow(m_symbol, PERIOD_CURRENT, 0, bars_forward + 1, l) < bars_forward + 1) return false;

      for(int k = 0; k < bars_forward; k++)
      {
         if(dir == WISE_BUY)
         {
            if(slBar < 0 && l[k] <= sl) slBar = k;
            if(tpBar < 0 && h[k] >= tp) tpBar = k;
         }
         else
         {
            if(slBar < 0 && h[k] >= sl) slBar = k;
            if(tpBar < 0 && l[k] <= tp) tpBar = k;
         }
         if(tpBar >= 0 && slBar >= 0) break;
      }
      return true;
   }

public:
   CRegimeLabels() { m_symbol = _Symbol; }

   void SetSymbol(string symbol) { m_symbol = symbol; }

   ENUM_MARKET_REGIME LabelFromState(ENUM_MARKET_STATE s)
   {
      return MarketStateToRegime(s);
   }

   ENUM_MARKET_REGIME LabelFromFutureOutcome(double entry, double sl, double tp,
                                             ENUM_WISE_DIRECTION dir, int bars_forward)
   {
      int tpBar = -1, slBar = -1;
      if(!SimulateForward(entry, sl, tp, dir, bars_forward, tpBar, slBar))
         return REGIME_UNKNOWN;

      bool tpHit = (tpBar >= 0);
      bool slHit = (slBar >= 0);
      int quarter = bars_forward / 4;
      if(quarter < 1) quarter = 1;

      if(tpHit && (!slHit || tpBar <= slBar))
      {
         if(tpBar < quarter) return REGIME_BREAKOUT;
         return REGIME_TREND;
      }
      if(slHit && (!tpHit || slBar < tpBar))
      {
         if(slBar < quarter) return REGIME_REVERSAL;
         return REGIME_RANGE;
      }
      return REGIME_UNKNOWN;
   }

   string RegimeName(ENUM_MARKET_REGIME r)
   {
      switch(r)
      {
         case REGIME_UNKNOWN:   return "UNKNOWN";
         case REGIME_TREND:     return "TREND";
         case REGIME_RANGE:     return "RANGE";
         case REGIME_BREAKOUT:  return "BREAKOUT";
         case REGIME_REVERSAL:  return "REVERSAL";
         case REGIME_UNSAFE:    return "UNSAFE";
      }
      return "UNKNOWN";
   }
};

#endif