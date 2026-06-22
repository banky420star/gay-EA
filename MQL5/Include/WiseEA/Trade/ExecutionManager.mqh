#ifndef WISEEA_EXECUTIONMANAGER_MQH
#define WISEEA_EXECUTIONMANAGER_MQH

#ifndef WISEEA_MAGIC_DEFINED
#define WISEEA_MAGIC_DEFINED
#define WISEEA_MAGIC 990100
#endif

#include <Trade\Trade.mqh>
#include "../Core/Types.mqh"
#include "../Core/Config.mqh"
#include "../Core/Logger.mqh"
#include "../Core/Utils.mqh"

class CExecutionManager
{
private:
   CTrade     m_trade;
   ulong      m_opened[];
   string     m_strategies[];
   int        m_openedCount;

public:
   CExecutionManager()
   {
      m_trade.SetExpertMagicNumber(WISEEA_MAGIC);
      m_trade.SetMarginMode();
      m_openedCount = 0;
   }

   bool Open(const TradeCandidate &c, const double lot, const SConfig &cfg, string &reason)
   {
      reason = "";

      if(c.direction == 0) { reason = "invalid direction"; LogReject(c, reason); return false; }
      if(c.symbol == "") { reason = "invalid symbol"; LogReject(c, reason); return false; }
      if(c.sl <= 0.0) { reason = "invalid SL"; LogReject(c, reason); return false; }
      if(c.tp <= 0.0) { reason = "invalid TP"; LogReject(c, reason); return false; }
      if(lot <= 0.0) { reason = "invalid lot"; LogReject(c, reason); return false; }
      if(!ValidateLot(c.symbol, lot, reason)) { LogReject(c, reason); return false; }

      m_trade.SetTypeFillingBySymbol(c.symbol);

      double spreadPts = SymbolSpreadPoints(c.symbol);
      if(spreadPts > cfg.max_spread_points)
      {
         reason = "spread too wide " + DoubleStr(spreadPts, 1) + ">" + DoubleStr(cfg.max_spread_points, 1);
         LogReject(c, reason);
         return false;
      }

      if(StringLen(c.reason) == 0)
      {
         reason = "missing score reason from caller";
         LogReject(c, reason);
         return false;
      }

      double price = (c.direction > 0) ? SymbolInfoDouble(c.symbol, SYMBOL_ASK)
                                       : SymbolInfoDouble(c.symbol, SYMBOL_BID);
      if(price <= 0.0) { reason = "no market price"; LogReject(c, reason); return false; }

      string comment = c.strategy_id;
      bool ok = false;
      if(c.direction > 0)
         ok = m_trade.Buy(lot, c.symbol, price, c.sl, c.tp, comment);
      else
         ok = m_trade.Sell(lot, c.symbol, price, c.sl, c.tp, comment);

      if(!ok)
      {
         reason = "CTrade failed rc=" + IntegerToString(m_trade.ResultRetcode())
                + " " + m_trade.ResultRetcodeDescription();
         CLogger::Instance().Error("Exec: " + reason);
         return false;
      }

      ulong ticket = m_trade.ResultOrder();
      if(ticket == 0) { reason = "no ticket returned"; CLogger::Instance().Error("Exec: " + reason); return false; }

      ArrayResize(m_opened, m_openedCount + 1);
      ArrayResize(m_strategies, m_openedCount + 1);
      m_opened[m_openedCount] = ticket;
      m_strategies[m_openedCount] = c.strategy_id;
      m_openedCount++;

      CLogger::Instance().Info("OPEN ticket=" + IntegerToString((long)ticket)
         + " sym=" + c.symbol
         + " dir=" + IntegerToString(c.direction)
         + " lot=" + DoubleStr(lot, 2)
         + " sl=" + DoubleStr(c.sl, _Digits)
         + " tp=" + DoubleStr(c.tp, _Digits)
         + " strat=" + c.strategy_id
         + " score=" + c.reason);

      reason = "ok";
      return true;
   }

   bool CloseTicket(ulong ticket, double volume = 0.0, string reason = "")
   {
      if(!PositionSelectByTicket(ticket))
      {
         CLogger::Instance().Warn("Close: ticket not found " + IntegerToString((long)ticket));
         return false;
      }

      bool ok;
      if(volume <= 0.0)
         ok = m_trade.PositionClose(ticket);
      else
         ok = m_trade.PositionClosePartial(ticket, volume);

      if(!ok)
      {
         CLogger::Instance().Error("Close failed ticket=" + IntegerToString((long)ticket)
            + " rc=" + IntegerToString(m_trade.ResultRetcode())
            + " " + m_trade.ResultRetcodeDescription());
         return false;
      }

      CLogger::Instance().Info("CLOSE ticket=" + IntegerToString((long)ticket)
         + " vol=" + DoubleStr(volume, 2)
         + " reason=" + reason);
      return true;
   }

   int OpenedCount() const { return m_openedCount; }
   ulong OpenedTicket(int idx) const
   {
      if(idx < 0 || idx >= m_openedCount) return 0;
      return m_opened[idx];
   }

private:
   bool ValidateLot(string sym, double lot, string &reason)
   {
      double minLot = SymbolInfoDouble(sym, SYMBOL_VOLUME_MIN);
      double maxLot = SymbolInfoDouble(sym, SYMBOL_VOLUME_MAX);
      double step   = SymbolInfoDouble(sym, SYMBOL_VOLUME_STEP);
      if(minLot <= 0.0) { reason = "no volume info"; return false; }
      if(lot < minLot) { reason = "lot below min " + DoubleStr(minLot, 2); return false; }
      if(lot > maxLot) { reason = "lot above max " + DoubleStr(maxLot, 2); return false; }
      if(step > 0.0)
      {
         double rounded = MathRound(lot / step) * step;
         if(!NearEqual(rounded, lot, step * 0.01))
         {
            reason = "lot not on step " + DoubleStr(step, 4);
            return false;
         }
      }
      return true;
   }

   double SymbolSpreadPoints(string sym)
   {
      double bid = SymbolInfoDouble(sym, SYMBOL_BID);
      double ask = SymbolInfoDouble(sym, SYMBOL_ASK);
      double pt  = SymbolInfoDouble(sym, SYMBOL_POINT);
      if(pt <= 0.0) return 0.0;
      return (ask - bid) / pt;
   }

   void LogReject(const TradeCandidate &c, const string reason)
   {
      CLogger::Instance().Warn("REJECT sym=" + c.symbol
         + " strat=" + c.strategy_id
         + " reason=" + reason);
   }
};

#endif