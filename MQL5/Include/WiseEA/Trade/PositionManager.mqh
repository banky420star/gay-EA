#ifndef WISEEA_POSITIONMANAGER_MQH
#define WISEEA_POSITIONMANAGER_MQH

#ifndef WISEEA_MAGIC_DEFINED
#define WISEEA_MAGIC_DEFINED
#define WISEEA_MAGIC 990100
#endif

#include "../Core/Types.mqh"
#include "../Core/Config.mqh"
#include "../Core/Logger.mqh"
#include "../Core/Utils.mqh"

typedef void (*PositionCallback)(ulong ticket);

class CPositionManager
{
private:
   ulong    m_tickets[];
   string   m_symbols[];
   string   m_strategies[];
   int      m_directions[];
   double   m_volumes[];
   int      m_count;

public:
   CPositionManager() { m_count = 0; }

   void Refresh()
   {
      m_count = 0;
      ArrayResize(m_tickets, 0);
      ArrayResize(m_symbols, 0);
      ArrayResize(m_strategies, 0);
      ArrayResize(m_directions, 0);
      ArrayResize(m_volumes, 0);

      int total = PositionsTotal();
      for(int i = 0; i < total; i++)
      {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0) continue;
         if(!PositionSelectByTicket(ticket)) continue;
         if((long)PositionGetInteger(POSITION_MAGIC) != WISEEA_MAGIC) continue;

         string sym = PositionGetString(POSITION_SYMBOL);
         string comment = PositionGetString(POSITION_COMMENT);
         long type = PositionGetInteger(POSITION_TYPE);
         int dir = (type == POSITION_TYPE_BUY) ? 1 : -1;
         double vol = PositionGetDouble(POSITION_VOLUME);

         ArrayResize(m_tickets, m_count + 1);
         ArrayResize(m_symbols, m_count + 1);
         ArrayResize(m_strategies, m_count + 1);
         ArrayResize(m_directions, m_count + 1);
         ArrayResize(m_volumes, m_count + 1);
         m_tickets[m_count] = ticket;
         m_symbols[m_count] = sym;
         m_strategies[m_count] = comment;
         m_directions[m_count] = dir;
         m_volumes[m_count] = vol;
         m_count++;
      }
   }

   int Count() const { return m_count; }

   int CountForSymbol(string symbol) const
   {
      int n = 0;
      for(int i = 0; i < m_count; i++)
         if(m_symbols[i] == symbol) n++;
      return n;
   }

   int CountForStrategy(string strategy_id) const
   {
      int n = 0;
      for(int i = 0; i < m_count; i++)
         if(m_strategies[i] == strategy_id) n++;
      return n;
   }

   double TotalLot() const
   {
      double s = 0.0;
      for(int i = 0; i < m_count; i++) s += m_volumes[i];
      return s;
   }

   void ForEach(PositionCallback cb)
   {
      for(int i = 0; i < m_count; i++)
         cb(m_tickets[i]);
   }

   ulong TicketAt(int idx) const
   {
      if(idx < 0 || idx >= m_count) return 0;
      return m_tickets[idx];
   }

   int DirectionAt(int idx) const
   {
      if(idx < 0 || idx >= m_count) return 0;
      return m_directions[idx];
   }

   string SymbolAt(int idx) const
   {
      if(idx < 0 || idx >= m_count) return "";
      return m_symbols[idx];
   }

   string StrategyAt(int idx) const
   {
      if(idx < 0 || idx >= m_count) return "";
      return m_strategies[idx];
   }

   double VolumeAt(int idx) const
   {
      if(idx < 0 || idx >= m_count) return 0.0;
      return m_volumes[idx];
   }

   int FindTicket(ulong ticket) const
   {
      for(int i = 0; i < m_count; i++)
         if(m_tickets[i] == ticket) return i;
      return -1;
   }

   double ChooseSL(const TradeCandidate &c, const SConfig &cfg)
   {
      double point = SymbolInfoDouble(c.symbol, SYMBOL_POINT);
      long stopsLevel = SymbolInfoInteger(c.symbol, SYMBOL_TRADE_STOPS_LEVEL);
      double minDist = stopsLevel * point;

      double entry = (c.entry > 0.0) ? c.entry :
                     ((c.direction > 0) ? SymbolInfoDouble(c.symbol, SYMBOL_ASK)
                                        : SymbolInfoDouble(c.symbol, SYMBOL_BID));

      double atrSL = AtrStop(c.symbol, c.direction, cfg.atr_period);
      double swingSL = StructureStop(c.symbol, c.direction, cfg.atr_period);

      double atrDist = MathAbs(entry - atrSL);
      double swingDist = MathAbs(entry - swingSL);

      double wider = (atrDist >= swingDist) ? atrSL : swingSL;

      double dist = MathAbs(entry - wider);
      if(dist < minDist) dist = minDist;

      double sl = (c.direction > 0) ? entry - dist : entry + dist;
      return sl;
   }

private:
   double AtrStop(string symbol, int direction, int period)
   {
      int handle = iATR(symbol, PERIOD_CURRENT, period);
      if(handle == INVALID_HANDLE) return 0.0;
      double buf[];
      if(CopyBuffer(handle, 0, 0, 1, buf) < 1) { IndicatorRelease(handle); return 0.0; }
      IndicatorRelease(handle);
      double atr = buf[0];
      double price = (direction > 0) ? SymbolInfoDouble(symbol, SYMBOL_ASK)
                                     : SymbolInfoDouble(symbol, SYMBOL_BID);
      double mult = 2.0;
      return (direction > 0) ? price - atr * mult : price + atr * mult;
   }

   double StructureStop(string symbol, int direction, int lookback)
   {
      if(lookback < 3) lookback = 20;
      int bars = Bars(symbol, PERIOD_CURRENT);
      if(bars < lookback + 1) lookback = bars - 1;
      if(lookback < 2) return 0.0;
      if(direction > 0)
      {
         int idx = iLowest(symbol, PERIOD_CURRENT, MODE_LOW, lookback, 1);
         if(idx < 0) return 0.0;
         return iLow(symbol, PERIOD_CURRENT, idx);
      }
      else
      {
         int idx = iHighest(symbol, PERIOD_CURRENT, MODE_HIGH, lookback, 1);
         if(idx < 0) return 0.0;
         return iHigh(symbol, PERIOD_CURRENT, idx);
      }
   }
};

#endif