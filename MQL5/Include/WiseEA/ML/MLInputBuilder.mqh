#ifndef WISEEA_MLINPUTBUILDER_MQH
#define WISEEA_MLINPUTBUILDER_MQH

#include <WiseEA/Core/Types.mqh>
#include <WiseEA/Core/Logger.mqh>
#include <WiseEA/Market/FeatureBuilder.mqh>
#include <WiseEA/ML/MLTypes.mqh>

#ifndef WISE_MODEL_INPUT_SIZE
#define WISE_MODEL_INPUT_SIZE (WISE_HISTORY_BARS * WISE_BAR_DESCR + 16)
#endif

class CMLInputBuilder
{
private:
   string             m_symbol;
   ENUM_TIMEFRAMES    m_tf;
   int                m_hAtr;
   int                m_hAdx;
   int                m_hRsi;
   bool               m_inited;

   int AtrPeriod() { return 14; }
   int AdxPeriod() { return 14; }
   int RsiPeriod() { return 14; }

public:
   CMLInputBuilder()
   {
      m_symbol = "";
      m_tf = PERIOD_CURRENT;
      m_hAtr = INVALID_HANDLE;
      m_hAdx = INVALID_HANDLE;
      m_hRsi = INVALID_HANDLE;
      m_inited = false;
   }

   bool Init(string symbol, ENUM_TIMEFRAMES tf)
   {
      m_symbol = symbol;
      m_tf = tf;
      m_hAtr = iATR(symbol, tf, AtrPeriod());
      m_hAdx = iADX(symbol, tf, AdxPeriod());
      m_hRsi = iRSI(symbol, tf, RsiPeriod(), PRICE_CLOSE);
      if(m_hAtr == INVALID_HANDLE || m_hAdx == INVALID_HANDLE || m_hRsi == INVALID_HANDLE)
      {
         CLogger::Instance().Error("MLInputBuilder: indicator init failed for " + symbol);
         return false;
      }
      m_inited = true;
      return true;
   }

   void Deinit()
   {
      if(m_hAtr != INVALID_HANDLE) IndicatorRelease(m_hAtr);
      if(m_hAdx != INVALID_HANDLE) IndicatorRelease(m_hAdx);
      if(m_hRsi != INVALID_HANDLE) IndicatorRelease(m_hRsi);
      m_hAtr = INVALID_HANDLE;
      m_hAdx = INVALID_HANDLE;
      m_hRsi = INVALID_HANDLE;
      m_inited = false;
   }

   bool Build(const TradeCandidate &c, const AccountSnapshot &acc, const StrategyHealth &health,
              double &features[], double &model_input[])
   {
      if(!m_inited) return false;
      int featLen = WISE_HISTORY_BARS * WISE_BAR_DESCR;
      if(ArraySize(features) < featLen) return false;

      ArrayResize(model_input, WISE_MODEL_INPUT_SIZE);
      for(int i = 0; i < featLen; i++)
         model_input[i] = features[i];

      int base = featLen;

      long spread = SymbolInfoInteger(m_symbol, SYMBOL_SPREAD);
      double spreadPts = (double)spread;

      double aBuf[], adxBuf[], rsiBuf[];
      ArraySetAsSeries(aBuf, true);
      ArraySetAsSeries(adxBuf, true);
      ArraySetAsSeries(rsiBuf, true);
      double atrV = 0.0, adxV = 0.0, rsiV = 0.0;
      if(CopyBuffer(m_hAtr, 0, 0, 1, aBuf) >= 1)    atrV = aBuf[0];
      if(CopyBuffer(m_hAdx, 0, 0, 1, adxBuf) >= 1)  adxV = adxBuf[0];
      if(CopyBuffer(m_hRsi, 0, 0, 1, rsiBuf) >= 1)  rsiV = rsiBuf[0];

      double price = SymbolInfoDouble(m_symbol, SYMBOL_BID);
      if(price <= 0.0)
      {
         double cl[];
         ArraySetAsSeries(cl, true);
         if(CopyClose(m_symbol, m_tf, 0, 1, cl) >= 1) price = cl[0];
      }
      double atrPct = (price > 0.0 && atrV > 0.0) ? (atrV / price) * 100.0 : 0.0;

      MqlDateTime dt;
      TimeToStruct(TimeCurrent(), dt);
      double pi2 = 2.0 * 3.14159265358979323846;
      double todSin = MathSin(pi2 * (double)dt.hour / 24.0);

      model_input[base + 0]  = (double)c.direction;
      model_input[base + 1]  = c.raw_score;
      model_input[base + 2]  = c.rr;
      model_input[base + 3]  = acc.drawdown_pct;
      model_input[base + 4]  = acc.free_margin;
      model_input[base + 5]  = health.winrate_20;
      model_input[base + 6]  = health.expectancy_20;
      model_input[base + 7]  = health.profit_factor_20;
      model_input[base + 8]  = health.drawdown_20;
      model_input[base + 9]  = (double)health.loss_streak;
      model_input[base + 10] = (double)health.trades_20;
      model_input[base + 11] = spreadPts;
      model_input[base + 12] = atrPct;
      model_input[base + 13] = adxV;
      model_input[base + 14] = rsiV;
      model_input[base + 15] = todSin;

      return true;
   }

   bool Inited() const { return m_inited; }
};

#endif