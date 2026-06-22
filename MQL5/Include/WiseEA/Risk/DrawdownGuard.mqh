#ifndef WISEEA_DRAWDOWNGUARD_MQH
#define WISEEA_DRAWDOWNGUARD_MQH

#include "../Core/Types.mqh"
#include "../Core/Config.mqh"
#include "../Core/Logger.mqh"
#include "../Core/Utils.mqh"

class CDrawdownGuard
{
private:
   double   m_equity_peak;
   double   m_cur_dd_pct;
   double   m_daily_pnl;
   double   m_weekly_pnl;
   datetime m_day_anchor;
   datetime m_week_anchor;
   string   m_state_path;

   void LoadState()
   {
      m_equity_peak = AccountInfoDouble(ACCOUNT_EQUITY);
      m_state_path  = "WiseEA\\risk_state.csv";
      int h = FileOpen(m_state_path, FILE_READ|FILE_CSV|FILE_ANSI, ',');
      if(h == INVALID_HANDLE)
         return;
      while(!FileIsEnding(h))
      {
         string line = FileReadString(h);
         if(StringLen(line) == 0) continue;
         string parts[];
         int n = CsvSplit(line, parts);
         if(n < 2) continue;
         if(parts[0] == "equity_peak")
            m_equity_peak = StringToDouble(parts[1]);
      }
      FileClose(h);
      double eq = AccountInfoDouble(ACCOUNT_EQUITY);
      if(eq > m_equity_peak) m_equity_peak = eq;
   }

   void SaveState()
   {
      int h = FileOpen(m_state_path, FILE_WRITE|FILE_CSV|FILE_ANSI, ',');
      if(h == INVALID_HANDLE) return;
      FileWriteString(h, "equity_peak," + DoubleToString(m_equity_peak, 8) + "\n");
      FileClose(h);
   }

   datetime DayStart(datetime t)
   {
      MqlDateTime s;
      TimeToStruct(t, s);
      s.hour = 0; s.min = 0; s.sec = 0;
      return StructToTime(s);
   }

   datetime WeekStart(datetime t)
   {
      MqlDateTime s;
      TimeToStruct(t, s);
      s.hour = 0; s.min = 0; s.sec = 0;
      int dow = s.day_of_week;
      int back = 0;
      if(dow == 0) back = 6;
      else back = dow - 1;
      datetime d = StructToTime(s) - back * 86400;
      return d;
   }

   double SumHistoryPnL(datetime from_time)
   {
      double pnl = 0.0;
      datetime to = TimeCurrent();
      if(!HistorySelect(from_time, to)) return 0.0;
      int deals = HistoryDealsTotal();
      for(int i = 0; i < deals; i++)
      {
         ulong ticket = HistoryDealGetTicket(i);
         if(ticket == 0) continue;
         ENUM_DEAL_TYPE dtype = (ENUM_DEAL_TYPE)HistoryDealGetInteger(ticket, DEAL_TYPE);
         if(dtype != DEAL_TYPE_BUY && dtype != DEAL_TYPE_SELL) continue;
         double profit = HistoryDealGetDouble(ticket, DEAL_PROFIT);
         double swap   = HistoryDealGetDouble(ticket, DEAL_SWAP);
         double comm   = HistoryDealGetDouble(ticket, DEAL_COMMISSION);
         pnl += profit + swap + comm;
      }
      return pnl;
   }

   double FloatingPnL()
   {
      double pnl = 0.0;
      int total = PositionsTotal();
      for(int i = 0; i < total; i++)
      {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0) continue;
         pnl += PositionGetDouble(POSITION_PROFIT);
         pnl += PositionGetDouble(POSITION_SWAP);
      }
      return pnl;
   }

public:
   CDrawdownGuard()
   {
      m_equity_peak   = 0.0;
      m_cur_dd_pct    = 0.0;
      m_daily_pnl     = 0.0;
      m_weekly_pnl    = 0.0;
      m_day_anchor    = 0;
      m_week_anchor   = 0;
      m_state_path    = "WiseEA\\risk_state.csv";
   }

   void Init()
   {
      LoadState();
      datetime now = TimeCurrent();
      m_day_anchor  = DayStart(now);
      m_week_anchor = WeekStart(now);
      Update();
   }

   void Update()
   {
      datetime now = TimeCurrent();
      datetime ds  = DayStart(now);
      datetime ws  = WeekStart(now);
      if(m_day_anchor < ds)  m_day_anchor  = ds;
      if(m_week_anchor < ws) m_week_anchor = ws;

      double equity  = AccountInfoDouble(ACCOUNT_EQUITY);
      double balance = AccountInfoDouble(ACCOUNT_BALANCE);
      if(equity > m_equity_peak)
      {
         m_equity_peak = equity;
         SaveState();
      }
      if(m_equity_peak <= 0.0)
      {
         m_equity_peak = equity;
         SaveState();
      }
      if(m_equity_peak > 0.0)
         m_cur_dd_pct = (m_equity_peak - equity) / m_equity_peak * 100.0;
      else
         m_cur_dd_pct = 0.0;

      m_daily_pnl  = SumHistoryPnL(m_day_anchor)  + FloatingPnL();
      m_weekly_pnl = SumHistoryPnL(m_week_anchor) + FloatingPnL();
   }

   double CurrentDrawdownPct() { return m_cur_dd_pct; }
   double DailyPnL()           { return m_daily_pnl; }
   double WeeklyPnL()          { return m_weekly_pnl; }
   double EquityPeak()         { return m_equity_peak; }

   bool DailyLimitHit(const SConfig &cfg)
   {
      double balance = AccountInfoDouble(ACCOUNT_BALANCE);
      if(balance <= 0.0) return false;
      double limit = -balance * cfg.max_daily_loss_pct / 100.0;
      return m_daily_pnl <= limit;
   }

   bool WeeklyLimitHit(const SConfig &cfg)
   {
      double balance = AccountInfoDouble(ACCOUNT_BALANCE);
      if(balance <= 0.0) return false;
      double limit = -balance * cfg.max_weekly_loss_pct / 100.0;
      return m_weekly_pnl <= limit;
   }

   bool AccountDdHit(const SConfig &cfg)
   {
      return m_cur_dd_pct >= cfg.max_account_drawdown_pct;
   }
};

#endif