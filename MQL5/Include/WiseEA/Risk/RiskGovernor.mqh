#ifndef WISEEA_RISKGOVERNOR_MQH
#define WISEEA_RISKGOVERNOR_MQH

#include <Trade\Trade.mqh>
#include "../Core/Types.mqh"
#include "../Core/Config.mqh"
#include "../Core/Logger.mqh"
#include "../Core/Utils.mqh"
#include "DrawdownGuard.mqh"
#include "ExposureGuard.mqh"
#include "LotSizer.mqh"

enum ENUM_VOL_ACTION
{
   VOL_NONE,
   VOL_BLOCK_NEW,
   VOL_REDUCE_RISK,
   VOL_CLOSE_PARTIAL,
   VOL_SAFE_MODE
};

class CRiskGovernor
{
private:
   CDrawdownGuard   m_dd;
   CExposureGuard   m_expo;
   CLotSizer        m_sizer;
   CTrade           m_trade;
   double           m_last_spread_points;
   double           m_last_atr_pct;
   double           m_dd_velocity;
   ENUM_MARKET_STATE m_last_state;

   double SpreadPoints(const string symbol)
   {
      double bid = SymbolInfoDouble(symbol, SYMBOL_BID);
      double ask = SymbolInfoDouble(symbol, SYMBOL_ASK);
      double pt  = SymbolInfoDouble(symbol, SYMBOL_POINT);
      if(pt <= 0.0) return 0.0;
      double sp = (ask - bid) / pt;
      if(sp < 0.0) sp = -sp;
      return sp;
   }

public:
   CRiskGovernor()
   {
      m_last_spread_points = 0.0;
      m_last_atr_pct       = 0.0;
      m_dd_velocity        = 0.0;
      m_last_state         = STATE_DEAD_MARKET;
   }

   void Init()
   {
      m_dd.Init();
      m_dd.Update();
      m_expo.Refresh();
   }

   CDrawdownGuard*   Drawdown() { return GetPointer(m_dd); }
   CExposureGuard*   Exposure() { return GetPointer(m_expo); }
   CLotSizer*        Sizer()    { return GetPointer(m_sizer); }

   void SetMarketContext(ENUM_MARKET_STATE state, double atr_pct)
   {
      m_last_state   = state;
      m_last_atr_pct = atr_pct;
   }

   ENUM_EXEC_MODE EvaluateMode(const SConfig &cfg)
   {
      m_dd.Update();
      double dd_pct = m_dd.CurrentDrawdownPct();
      double ratio  = (cfg.max_account_drawdown_pct > 0.0)
                      ? dd_pct / cfg.max_account_drawdown_pct : 0.0;
      double bal    = AccountInfoDouble(ACCOUNT_BALANCE);
      double daily  = m_dd.DailyPnL();
      double weekly = m_dd.WeeklyPnL();

      CLogger::Instance().Info("EvaluateMode: bal=" + DoubleToString(bal, 2) +
                                " dailyPnL=" + DoubleToString(daily, 2) +
                                " weeklyPnL=" + DoubleToString(weekly, 2) +
                                " dd%=" + DoubleToString(dd_pct, 2) +
                                " ratio=" + DoubleToString(ratio, 3) +
                                " dailyLim=" + DoubleToString(-bal * cfg.max_daily_loss_pct / 100.0, 2) +
                                " weeklyLim=" + DoubleToString(-bal * cfg.max_weekly_loss_pct / 100.0, 2));

      if(m_dd.DailyLimitHit(cfg))   { CLogger::Instance().Warn("EvaluateMode: PAUSED by daily_loss_limit");  return MODE_PAUSED; }
      if(m_dd.WeeklyLimitHit(cfg))  { CLogger::Instance().Warn("EvaluateMode: PAUSED by weekly_loss_limit"); return MODE_PAUSED; }
      if(ratio >= 0.90)             { CLogger::Instance().Warn("EvaluateMode: PAUSED by dd ratio>=0.9");     return MODE_PAUSED; }
      if(ratio >= 0.70)             { CLogger::Instance().Info("EvaluateMode: SAFE by dd ratio>=0.7");      return MODE_SAFE; }
      if(daily < 0.0 &&
         daily <= -bal * cfg.max_daily_loss_pct / 100.0 * 0.5)
      { CLogger::Instance().Info("EvaluateMode: SAFE by daily approaching limit"); return MODE_SAFE; }
      if(ratio >= 0.50)             { CLogger::Instance().Info("EvaluateMode: REDUCED by dd ratio>=0.5");   return MODE_REDUCED; }
      return MODE_LIVE;
   }

   bool Approve(const TradeCandidate &c, const ScoreBreakdown &score,
                const ENUM_EXEC_MODE mode, const SConfig &cfg, string &reason_out)
   {
      reason_out = "ok";

      if(mode == MODE_PAUSED)
      {
         reason_out = "mode_paused";
         return false;
      }

      m_dd.Update();
      m_expo.Refresh();

      double sp = SpreadPoints(c.symbol);
      m_last_spread_points = sp;
      if(sp > cfg.max_spread_points)
      {
         reason_out = "spread:" + DoubleToString(sp, 1) + ">" + DoubleToString(cfg.max_spread_points, 1);
         return false;
      }

      double balance    = AccountInfoDouble(ACCOUNT_BALANCE);
      double equity     = AccountInfoDouble(ACCOUNT_EQUITY);
      double free_margin = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
      if(balance > 0.0)
      {
         double required = balance * cfg.min_free_margin_pct / 100.0;
         if(free_margin < required)
         {
            reason_out = "free_margin:" + DoubleToString(free_margin, 2) + "<" + DoubleToString(required, 2);
            return false;
         }
      }

      if(m_dd.DailyLimitHit(cfg))
      {
         reason_out = "daily_loss_limit_hit";
         return false;
      }
      if(m_dd.WeeklyLimitHit(cfg))
      {
         reason_out = "weekly_loss_limit_hit";
         return false;
      }
      if(m_dd.AccountDdHit(cfg))
      {
         reason_out = "account_drawdown_hit";
         return false;
      }

      if(m_expo.OpenTotal() >= cfg.max_open_trades)
      {
         reason_out = "max_open_trades:" + IntegerToString(m_expo.OpenTotal());
         return false;
      }
      if(m_expo.OpenForSymbol(c.symbol) >= cfg.max_trades_per_symbol)
      {
         reason_out = "max_trades_per_symbol:" + c.symbol;
         return false;
      }
      if(m_expo.OpenForStrategy(c.strategy_id) >= cfg.max_trades_per_strategy)
      {
         reason_out = "max_trades_per_strategy:" + c.strategy_id;
         return false;
      }

      double projected_lot = m_sizer.Size(c, score, g_health_placeholder(), mode, cfg,
                                          m_dd.CurrentDrawdownPct(), sp);
      if(projected_lot <= 0.0)
      {
         reason_out = "lot_sizer_zero";
         return false;
      }
      if(m_expo.TotalLot() + projected_lot > cfg.max_total_lot)
      {
         reason_out = "max_total_lot:" + DoubleToString(m_expo.TotalLot() + projected_lot, 2);
         return false;
      }

      ENUM_VOL_ACTION vol = VolAction(m_last_state, sp, m_last_atr_pct, cfg);
      if(vol == VOL_BLOCK_NEW)
      {
         reason_out = "vol_protection_block";
         return false;
      }

      reason_out = "ok";
      return true;
   }

   bool EmergencyCloseAll(const SConfig &cfg)
   {
      m_trade.LogLevel(LOG_LEVEL_ERRORS);
      m_expo.Refresh();
      int total = PositionsTotal();
      if(total == 0) return true;
      bool all_ok = true;
      for(int i = total - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0) continue;
         if(!PositionSelectByTicket(ticket)) continue;
         if(!m_trade.PositionClose(ticket))
         {
            CLogger::Instance().Error("RiskGovernor: emergency close failed ticket=" + IntegerToString((long)ticket) +
                                      " err=" + IntegerToString(m_trade.ResultRetcode()));
            all_ok = false;
         }
      }
      CLogger::Instance().Warn("RiskGovernor: EmergencyCloseAll executed; ok=" + IntegerToString(all_ok ? 1 : 0));
      return all_ok;
   }

   ENUM_VOL_ACTION VolAction(const ENUM_MARKET_STATE state, const double spread_points,
                             const double atr_pct, const SConfig &cfg)
   {
      m_last_atr_pct = atr_pct;

      double dd = m_dd.CurrentDrawdownPct();
      double dd_ratio = (cfg.max_account_drawdown_pct > 0.0)
                        ? dd / cfg.max_account_drawdown_pct : 0.0;

      double spread_ratio = (cfg.max_spread_points > 0.0)
                            ? spread_points / cfg.max_spread_points : 0.0;

      if(state == STATE_UNSAFE_VOLATILITY)
         return VOL_SAFE_MODE;

      if(spread_ratio >= 2.0)
         return VOL_BLOCK_NEW;
      if(spread_ratio >= 1.5)
         return VOL_REDUCE_RISK;

      if(atr_pct > 0.0 && atr_pct >= 3.0)
         return VOL_BLOCK_NEW;
      if(atr_pct > 0.0 && atr_pct >= 2.0)
         return VOL_REDUCE_RISK;

      if(dd_ratio >= 0.9) return VOL_BLOCK_NEW;
      if(dd_ratio >= 0.75) return VOL_CLOSE_PARTIAL;
      if(dd_ratio >= 0.5)  return VOL_REDUCE_RISK;

      if(spread_ratio >= 1.0) return VOL_REDUCE_RISK;
      if(spread_ratio >= 0.75) return VOL_SAFE_MODE;

      return VOL_NONE;
   }

   double LastSpreadPoints() const { return m_last_spread_points; }
   double LastAtrPct()       const { return m_last_atr_pct; }

private:
   StrategyHealthStats g_health_placeholder()
   {
      StrategyHealthStats h;
      h.trades_20 = 0;
      h.winrate_20 = 0.0;
      h.expectancy_20 = 0.0;
      h.profit_factor_20 = 0.0;
      h.drawdown_20 = 0.0;
      h.average_r_20 = 0.0;
      h.loss_streak = 0;
      h.last_trade_time = 0;
      h.status = STRATEGY_ACTIVE;
      return h;
   }
};

#endif