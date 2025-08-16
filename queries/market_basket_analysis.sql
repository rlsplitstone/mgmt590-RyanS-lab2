-- Market Basket Analysis for NVIDIA Stock
-- Dataset: lab2_nvda_stock
-- Table: lab2_nvda_stock_table

-- Note: Traditional market basket analysis is for transaction data with multiple items
-- This is an adaptation for stock market analysis looking at combinations of technical indicators and patterns

-- 1. Generate Technical Indicators as "Items" in the Basket
WITH technical_indicators AS (
  SELECT
    Date,
    Close,
    Open,
    High,
    Low,
    Volume,
    
    -- Calculate RSI (14-day)
    AVG(CASE WHEN Close > LAG(Close) OVER(ORDER BY Date) 
             THEN Close - LAG(Close) OVER(ORDER BY Date) ELSE 0 END) 
        OVER(ORDER BY Date ROWS BETWEEN 13 PRECEDING AND CURRENT ROW) /
    NULLIF(AVG(CASE WHEN Close < LAG(Close) OVER(ORDER BY Date) 
             THEN ABS(Close - LAG(Close) OVER(ORDER BY Date)) ELSE 0 END) 
        OVER(ORDER BY Date ROWS BETWEEN 13 PRECEDING AND CURRENT ROW), 0) AS rs,
    
    -- Calculate Moving Averages
    AVG(Close) OVER(ORDER BY Date ROWS BETWEEN 19 PRECEDING AND CURRENT ROW) AS ma_20,
    AVG(Close) OVER(ORDER BY Date ROWS BETWEEN 49 PRECEDING AND CURRENT ROW) AS ma_50,
    AVG(Close) OVER(ORDER BY Date ROWS BETWEEN 199 PRECEDING AND CURRENT ROW) AS ma_200,
    
    -- Calculate Bollinger Bands
    AVG(Close) OVER(ORDER BY Date ROWS BETWEEN 19 PRECEDING AND CURRENT ROW) AS bb_middle,
    AVG(Close) OVER(ORDER BY Date ROWS BETWEEN 19 PRECEDING AND CURRENT ROW) + 
      2 * STDDEV(Close) OVER(ORDER BY Date ROWS BETWEEN 19 PRECEDING AND CURRENT ROW) AS bb_upper,
    AVG(Close) OVER(ORDER BY Date ROWS BETWEEN 19 PRECEDING AND CURRENT ROW) - 
      2 * STDDEV(Close) OVER(ORDER BY Date ROWS BETWEEN 19 PRECEDING AND CURRENT ROW) AS bb_lower,
    
    -- Calculate MACD components
    AVG(Close) OVER(ORDER BY Date ROWS BETWEEN 11 PRECEDING AND CURRENT ROW) AS ema_12,
    AVG(Close) OVER(ORDER BY Date ROWS BETWEEN 25 PRECEDING AND CURRENT ROW) AS ema_26,
    
    -- Candlestick patterns
    CASE WHEN ABS(Close - Open) < 0.001 * ((High + Low)/2) THEN 'Doji' ELSE NULL END AS doji_pattern,
    CASE WHEN Close > Open AND Close > LAG(Close) OVER(ORDER BY Date) AND Open < LAG(Open) OVER(ORDER BY Date)
         THEN 'Bullish_Engulfing' ELSE NULL END AS bullish_engulfing,
    CASE WHEN Close < Open AND Close < LAG(Close) OVER(ORDER BY Date) AND Open > LAG(Open) OVER(ORDER BY Date)
         THEN 'Bearish_Engulfing' ELSE NULL END AS bearish_engulfing
  FROM
    `mgmt599-ryansplitstone-lab1b.lab2_nvda_stock.lab2_nvda_stock_table`
),

-- Create indicator "baskets" for each day
indicator_baskets AS (
  SELECT
    Date,
    Close,
    [
      -- RSI signals
      IF(100 - 100/(1+rs) > 70, 'RSI_Overbought', NULL),
      IF(100 - 100/(1+rs) < 30, 'RSI_Oversold', NULL),
      
      -- Moving average signals
      IF(Close > ma_20, 'Above_MA20', NULL),
      IF(Close < ma_20, 'Below_MA20', NULL),
      IF(Close > ma_50, 'Above_MA50', NULL),
      IF(Close < ma_50, 'Below_MA50', NULL),
      IF(Close > ma_200, 'Above_MA200', NULL),
      IF(Close < ma_200, 'Below_MA200', NULL),
      IF(ma_20 > ma_50, 'MA20_Above_MA50', NULL),
      IF(ma_50 > ma_200, 'MA50_Above_MA200', NULL),
      
      -- Bollinger Band signals
      IF(Close > bb_upper, 'Above_BB_Upper', NULL),
      IF(Close < bb_lower, 'Below_BB_Lower', NULL),
      IF(Close BETWEEN bb_lower AND bb_upper, 'Inside_BB', NULL),
      
      -- MACD signals
      IF(ema_12 > ema_26, 'MACD_Positive', NULL),
      IF(ema_12 < ema_26, 'MACD_Negative', NULL),
      
      -- Candlestick patterns
      doji_pattern,
      bullish_engulfing,
      bearish_engulfing
    ] AS indicator_basket,
    
    -- Forward return to use for association rules
    LEAD(Close, 5) OVER(ORDER BY Date) / Close - 1 AS next_5d_return
  FROM
    technical_indicators
  WHERE
    ma_200 IS NOT NULL  -- Ensure we have all indicators calculated
),

-- Flatten the array of indicators to get one row per indicator per day
flat_indicators AS (
  SELECT
    Date,
    Close,
    indicator,
    next_5d_return,
    -- Create result bucket
    CASE
      WHEN next_5d_return > 0.05 THEN 'Strong_Up'
      WHEN next_5d_return BETWEEN 0.01 AND 0.05 THEN 'Moderate_Up'
      WHEN next_5d_return BETWEEN -0.01 AND 0.01 THEN 'Flat'
      WHEN next_5d_return BETWEEN -0.05 AND -0.01 THEN 'Moderate_Down'
      WHEN next_5d_return < -0.05 THEN 'Strong_Down'
      ELSE NULL
    END AS return_bucket
  FROM
    indicator_baskets,
    UNNEST(indicator_basket) AS indicator
  WHERE
    indicator IS NOT NULL
    AND next_5d_return IS NOT NULL
)

-- Association Analysis: What indicators frequently occur together and lead to specific returns?
SELECT
  indicator,
  COUNT(*) AS frequency,
  -- Support: How often this indicator appears
  COUNT(*) / (SELECT COUNT(DISTINCT Date) FROM flat_indicators) AS support,
  
  -- Confidence: Given this indicator, how likely is each outcome?
  COUNTIF(return_bucket = 'Strong_Up') / COUNT(*) AS conf_strong_up,
  COUNTIF(return_bucket = 'Moderate_Up') / COUNT(*) AS conf_moderate_up,
  COUNTIF(return_bucket = 'Flat') / COUNT(*) AS conf_flat,
  COUNTIF(return_bucket = 'Moderate_Down') / COUNT(*) AS conf_moderate_down,
  COUNTIF(return_bucket = 'Strong_Down') / COUNT(*) AS conf_strong_down,
  
  -- Average return with this indicator
  AVG(next_5d_return) AS avg_5d_return,
  
  -- Most common outcome with this indicator
  ARRAY_AGG(STRUCT(return_bucket, COUNT(*) AS cnt) ORDER BY COUNT(*) DESC LIMIT 1)[OFFSET(0)].return_bucket AS most_common_outcome
FROM
  flat_indicators
GROUP BY
  indicator
HAVING
  COUNT(*) >= 5  -- Filter out rare indicators
ORDER BY
  frequency DESC;

-- 2. Analyze Combinations of Indicators (Apriori algorithm simplified)
WITH indicator_combinations AS (
  SELECT
    a.Date,
    a.indicator AS indicator1,
    b.indicator AS indicator2,
    a.next_5d_return,
    a.return_bucket
  FROM
    flat_indicators a
  JOIN
    flat_indicators b
  ON
    a.Date = b.Date
    AND a.indicator < b.indicator  -- Avoid duplicates like (A,B) and (B,A)
  WHERE
    a.next_5d_return IS NOT NULL
)

-- Find meaningful indicator pairs
SELECT
  indicator1,
  indicator2,
  COUNT(*) AS combination_count,
  -- Support for the combination
  COUNT(*) / (SELECT COUNT(DISTINCT Date) FROM flat_indicators) AS support,
  
  -- Average return for this combination
  AVG(next_5d_return) AS avg_5d_return,
  
  -- Outcome distribution
  COUNTIF(return_bucket = 'Strong_Up') / COUNT(*) AS pct_strong_up,
  COUNTIF(return_bucket = 'Moderate_Up') / COUNT(*) AS pct_moderate_up,
  COUNTIF(return_bucket = 'Flat') / COUNT(*) AS pct_flat,
  COUNTIF(return_bucket = 'Moderate_Down') / COUNT(*) AS pct_moderate_down,
  COUNTIF(return_bucket = 'Strong_Down') / COUNT(*) AS pct_strong_down,
  
  -- Most common outcome
  ARRAY_AGG(STRUCT(return_bucket, COUNT(*) AS cnt) ORDER BY COUNT(*) DESC LIMIT 1)[OFFSET(0)].return_bucket AS most_common_outcome
FROM
  indicator_combinations
GROUP BY
  indicator1, indicator2
HAVING
  COUNT(*) >= 5  -- Minimum support
ORDER BY
  avg_5d_return DESC;

-- 3. Analyze Trading Rules Based on Combinations
WITH indicator_combinations AS (
  SELECT
    a.Date,
    a.indicator AS indicator1,
    b.indicator AS indicator2,
    a.next_5d_return,
    a.return_bucket
  FROM
    flat_indicators a
  JOIN
    flat_indicators b
  ON
    a.Date = b.Date
    AND a.indicator < b.indicator
  WHERE
    a.next_5d_return IS NOT NULL
),

-- Define trading rules (example: specific combinations with strong predictive power)
trading_rules AS (
  SELECT
    Date,
    CONCAT(indicator1, ' + ', indicator2) AS rule_name,
    next_5d_return,
    return_bucket,
    -- Classify rules
    CASE
      -- RSI Oversold + Price Below MA50 (potential buy signal)
      WHEN (indicator1 = 'RSI_Oversold' AND indicator2 = 'Below_MA50') OR
           (indicator1 = 'Below_MA50' AND indicator2 = 'RSI_Oversold')
      THEN 'Buy_Signal'
      
      -- RSI Overbought + Price Above MA50 (potential sell signal)
      WHEN (indicator1 = 'RSI_Overbought' AND indicator2 = 'Above_MA50') OR
           (indicator1 = 'Above_MA50' AND indicator2 = 'RSI_Overbought')
      THEN 'Sell_Signal'
      
      -- Bullish Engulfing + Below BB Lower (potential reversal up)
      WHEN (indicator1 = 'Bullish_Engulfing' AND indicator2 = 'Below_BB_Lower') OR
           (indicator1 = 'Below_BB_Lower' AND indicator2 = 'Bullish_Engulfing')
      THEN 'Strong_Reversal_Up'
      
      -- Bearish Engulfing + Above BB Upper (potential reversal down)
      WHEN (indicator1 = 'Bearish_Engulfing' AND indicator2 = 'Above_BB_Upper') OR
           (indicator1 = 'Above_BB_Upper' AND indicator2 = 'Bearish_Engulfing')
      THEN 'Strong_Reversal_Down'
      
      -- Other combinations of interest
      WHEN (indicator1 = 'MACD_Positive' AND indicator2 = 'Above_MA200') OR
           (indicator1 = 'Above_MA200' AND indicator2 = 'MACD_Positive')
      THEN 'Strong_Uptrend'
      
      WHEN (indicator1 = 'MACD_Negative' AND indicator2 = 'Below_MA200') OR
           (indicator1 = 'Below_MA200' AND indicator2 = 'MACD_Negative')
      THEN 'Strong_Downtrend'
      
      ELSE 'Other'
    END AS rule_type
  FROM
    indicator_combinations
)

-- Evaluate trading rule performance
SELECT
  rule_type,
  COUNT(*) AS occurrences,
  
  -- Average return for each rule type
  AVG(next_5d_return) AS avg_5d_return,
  STDDEV(next_5d_return) AS stddev_5d_return,
  
  -- Win rate (positive returns)
  COUNTIF(next_5d_return > 0) / COUNT(*) AS win_rate,
  
  -- Return distribution
  COUNTIF(return_bucket = 'Strong_Up') / COUNT(*) AS pct_strong_up,
  COUNTIF(return_bucket = 'Moderate_Up') / COUNT(*) AS pct_moderate_up,
  COUNTIF(return_bucket = 'Flat') / COUNT(*) AS pct_flat,
  COUNTIF(return_bucket = 'Moderate_Down') / COUNT(*) AS pct_moderate_down,
  COUNTIF(return_bucket = 'Strong_Down') / COUNT(*) AS pct_strong_down,
  
  -- Risk-reward metrics
  AVG(IF(next_5d_return > 0, next_5d_return, 0)) / NULLIF(ABS(AVG(IF(next_5d_return < 0, next_5d_return, 0))), 0) AS reward_risk_ratio,
  
  -- Expectancy (average return per trade)
  AVG(next_5d_return) AS expectancy
FROM
  trading_rules
WHERE
  rule_type != 'Other'  -- Focus on defined trading rules
GROUP BY
  rule_type
ORDER BY
  expectancy DESC;
