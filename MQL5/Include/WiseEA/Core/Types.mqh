#ifndef WISEEA_TYPES_MQH
#define WISEEA_TYPES_MQH

enum ENUM_MARKET_STATE
{
   STATE_TREND,
   STATE_RANGE,
   STATE_BREAKOUT_EXPANSION,
   STATE_REVERSAL_ZONE,
   STATE_DEAD_MARKET,
   STATE_UNSAFE_VOLATILITY
};

enum ENUM_STRATEGY_STATUS
{
   STRATEGY_ACTIVE,
   STRATEGY_REDUCED,
   STRATEGY_PAUSED,
   STRATEGY_QUARANTINED
};

enum ENUM_EXEC_MODE
{
   MODE_LIVE,
   MODE_REDUCED,
   MODE_SAFE,
   MODE_PAUSED
};

struct TradeCandidate
{
   string   strategy_id;
   string   symbol;
   int      direction;
   double   entry;
   double   sl;
   double   tp;
   double   rr;
   double   raw_score;
   string   reason;
   datetime time;
};

struct ScoreBreakdown
{
   double   signal;
   double   regime_fit;
   double   strategy_health;
   double   execution;
   double   risk_state;
   double   finalScore;
};

struct StrategyHealthStats
{
   int      trades_20;
   double   winrate_20;
   double   expectancy_20;
   double   profit_factor_20;
   double   drawdown_20;
   double   average_r_20;
   int      loss_streak;
   datetime last_trade_time;
   ENUM_STRATEGY_STATUS status;
};

#define STRAT_TREND_PULLBACK         "trend_pullback"
#define STRAT_BREAKOUT_EXPANSION     "breakout_expansion"
#define STRAT_RANGE_REVERSION        "range_reversion"
#define STRAT_DIVERGENCE_REVERSAL    "divergence_reversal"
#define STRAT_VOL_PROTECTION         "vol_protection"

enum ENUM_WISE_DIRECTION
{
   WISE_NONE = 0,
   WISE_BUY  = 1,
   WISE_SELL = -1
};

enum ENUM_MARKET_REGIME
{
   REGIME_UNKNOWN = 0,
   REGIME_TREND,
   REGIME_RANGE,
   REGIME_BREAKOUT,
   REGIME_REVERSAL,
   REGIME_UNSAFE
};

enum ENUM_TRADE_ACTION
{
   ACTION_BLOCK = 0,
   ACTION_TRADE,
   ACTION_REDUCE_RISK,
   ACTION_SAFE_MODE
};

struct AccountSnapshot
{
   double   balance;
   double   equity;
   double   floating_profit;
   double   drawdown_pct;
   double   free_margin;
};

struct StrategyHealth
{
   string   strategy_id;
   int      trades_20;
   double   winrate_20;
   double   expectancy_20;
   double   profit_factor_20;
   double   drawdown_20;
   int      loss_streak;
};

struct MLDecision
{
   bool                 available;
   ENUM_TRADE_ACTION    action;
   double               regime_trend_prob;
   double               regime_range_prob;
   double               regime_breakout_prob;
   double               regime_reversal_prob;
   double               unsafe_prob;
   double               director_score;
   double               critic_score;
   double               expected_r;
   double               confidence;
   double               risk_multiplier;
   string               reason;
};

ENUM_MARKET_REGIME MarketStateToRegime(ENUM_MARKET_STATE s)
{
   switch(s)
   {
      case STATE_TREND:               return REGIME_TREND;
      case STATE_RANGE:               return REGIME_RANGE;
      case STATE_BREAKOUT_EXPANSION:  return REGIME_BREAKOUT;
      case STATE_REVERSAL_ZONE:       return REGIME_REVERSAL;
      case STATE_UNSAFE_VOLATILITY:   return REGIME_UNSAFE;
      case STATE_DEAD_MARKET:         return REGIME_UNKNOWN;
      default:                        return REGIME_UNKNOWN;
   }
}

ENUM_WISE_DIRECTION DirectionFromInt(int d)
{
   if(d == 1)  return WISE_BUY;
   if(d == -1) return WISE_SELL;
   return WISE_NONE;
}

#endif