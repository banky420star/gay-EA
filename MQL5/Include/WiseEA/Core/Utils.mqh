#ifndef WISEEA_UTILS_MQH
#define WISEEA_UTILS_MQH

string TimeStr(datetime t)
{
   return TimeToString(t, TIME_DATE|TIME_SECONDS);
}

string DoubleStr(double v, int digits)
{
   return DoubleToString(v, digits);
}

bool NearEqual(double a, double b, double eps)
{
   double d = a - b;
   if(d < 0.0) d = -d;
   return d <= eps;
}

double TickValueAdjusted(string symbol, double points)
{
   double tv = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_VALUE);
   double ts = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE);
   if(ts <= 0.0) return 0.0;
   return tv * (points * _Point / ts);
}

int PointsToSlippagePoints(string symbol, double price_distance)
{
   double point = SymbolInfoDouble(symbol, SYMBOL_POINT);
   if(point <= 0.0) return 0;
   return (int)MathRound(price_distance / point);
}

int CsvSplit(string line, string &parts[])
{
   ArrayResize(parts, 0);
   if(StringLen(line) == 0) return 0;
   int count = 0;
   int start = 0;
   int len = StringLen(line);
   for(int i = 0; i <= len; i++)
   {
      bool isSep = (i == len) || (StringGetCharacter(line, i) == ',');
      if(isSep)
      {
         ArrayResize(parts, count + 1);
         parts[count] = StringSubstr(line, start, i - start);
         count++;
         start = i + 1;
      }
   }
   return count;
}

#endif