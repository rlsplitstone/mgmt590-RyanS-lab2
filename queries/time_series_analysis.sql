-- Time Series Analysis for NVIDIA Stock
-- Dataset: lab2_nvda_stock
-- Table: lab2_nvda_stock_table

-- 1. Basic Time Series Statistics
SELECT
  EXTRACT(YEAR FROM Date) AS year,
  COUNT(*) AS trading_days,
  MIN(Close) AS min_price,
  MAX(Close) AS max_price,
  AVG(Close) AS avg_price,
  STDDEV(Close) AS price_stddev,
  (MAX(Close) - MIN(Close))/MIN(Close) * 100 AS yearly_range_percent
FROM
  `mgmt599-ryansplitstone-lab1b.lab2_nvda_stock.lab2_nvda_stock_table`
GROUP BY
  year
ORDER BY
  year;

-- 2. Moving Averages Calculation
WITH moving_avgs AS (
  SELECT
    Date,
    Close,
    AVG(Close) OVER(ORDER BY Date ROWS BETWEEN 19 PRECEDING AND CURRENT ROW) AS ma_20,
    AVG(Close) OVER(ORDER BY Date ROWS BETWEEN 49 PRECEDING AND CURRENT ROW) AS ma_50,
    AVG(Close) OVER(ORDER BY Date ROWS BETWEEN 199 PRECEDING AND CURRENT ROW) AS ma_200
  FROM
    `mgmt599-ryansplitstone-lab1b.lab2_nvda_stock.lab2_nvda_stock_table`
)
SELECT
  Date,
  Close,
  ma_20,
  ma_50,
  ma_200,
  CASE
    WHEN ma_50 > ma_200 THEN 'BULLISH'
    WHEN ma_50 < ma_200 THEN 'BEARISH'
    ELSE 'NEUTRAL'
  END AS market_trend,
  CASE
    WHEN Close > ma_20 AND Close > ma_50 AND Close > ma_200 THEN 'STRONG_BULLISH'
    WHEN Close < ma_20 AND Close < ma_50 AND Close < ma_200 THEN 'STRONG_BEARISH'
    ELSE 'MIXED'
  END AS price_strength
FROM
  moving_avgs
WHERE
  ma_200 IS NOT NULL
ORDER BY
  Date DESC;

-- 3. Time Series Decomposition
WITH date_parts AS (
  SELECT
    Date,
    Close,
    EXTRACT(YEAR FROM Date) AS year,
    EXTRACT(MONTH FROM Date) AS month,
    EXTRACT(DAY FROM Date) AS day,
    EXTRACT(DAYOFWEEK FROM Date) AS day_of_week
  FROM
    `mgmt599-ryansplitstone-lab1b.lab2_nvda_stock.lab2_nvda_stock_table`
),
-- Calculate trend component (30-day moving average)
trend AS (
  SELECT
    Date,
    Close,
    AVG(Close) OVER(ORDER BY Date ROWS BETWEEN 14 PRECEDING AND 15 FOLLOWING) AS trend_component
  FROM
    `mgmt599-ryansplitstone-lab1b.lab2_nvda_stock.lab2_nvda_stock_table`
),
-- Calculate seasonal component (by month)
monthly_seasonality AS (
  SELECT
    month,
    AVG(Close / trend_component) AS seasonal_factor
  FROM
    trend
    JOIN date_parts USING(Date, Close)
  WHERE
    trend_component IS NOT NULL
  GROUP BY
    month
)
-- Combine components and calculate residual
SELECT
  t.Date,
  dp.year,
  dp.month,
  dp.day_of_week,
  t.Close AS actual_price,
  t.trend_component AS trend,
  ms.seasonal_factor AS seasonal_factor,
  t.trend_component * ms.seasonal_factor AS season_adjusted_trend,
  t.Close / (t.trend_component * ms.seasonal_factor) AS residual
FROM
  trend t
  JOIN date_parts dp ON t.Date = dp.Date
  JOIN monthly_seasonality ms ON dp.month = ms.month
WHERE
  t.trend_component IS NOT NULL
ORDER BY
  t.Date;

-- 4. Year-over-Year Analysis
WITH yoy_data AS (
  SELECT
    Date,
    Close,
    EXTRACT(YEAR FROM Date) AS year,
    EXTRACT(MONTH FROM Date) AS month,
    EXTRACT(DAY FROM Date) AS day,
    LAG(Close, 252) OVER(ORDER BY Date) AS prev_year_close
  FROM
    `mgmt599-ryansplitstone-lab1b.lab2_nvda_stock.lab2_nvda_stock_table`
)
SELECT
  Date,
  year,
  month,
  day,
  Close,
  prev_year_close,
  (Close - prev_year_close) / prev_year_close * 100 AS yoy_percent_change,
  CASE
    WHEN (Close - prev_year_close) / prev_year_close > 0.5 THEN 'STRONG_GROWTH'
    WHEN (Close - prev_year_close) / prev_year_close BETWEEN 0 AND 0.5 THEN 'MODERATE_GROWTH'
    WHEN (Close - prev_year_close) / prev_year_close BETWEEN -0.5 AND 0 THEN 'MODERATE_DECLINE'
    WHEN (Close - prev_year_close) / prev_year_close < -0.5 THEN 'STRONG_DECLINE'
    ELSE 'NEUTRAL'
  END AS yoy_performance
FROM
  yoy_data
WHERE
  prev_year_close IS NOT NULL
ORDER BY
  Date DESC;

-- 5. Anomaly Detection
WITH price_stats AS (
  SELECT
    Date,
    Close,
    Volume,
    (Close - LAG(Close) OVER(ORDER BY Date)) / LAG(Close) OVER(ORDER BY Date) AS daily_return,
    AVG((Close - LAG(Close) OVER(ORDER BY Date)) / LAG(Close) OVER(ORDER BY Date)) OVER(ORDER BY Date ROWS BETWEEN 19 PRECEDING AND CURRENT ROW) AS avg_20d_return,
    STDDEV((Close - LAG(Close) OVER(ORDER BY Date)) / LAG(Close) OVER(ORDER BY Date)) OVER(ORDER BY Date ROWS BETWEEN 19 PRECEDING AND CURRENT ROW) AS stddev_20d_return,
    AVG(Volume) OVER(ORDER BY Date ROWS BETWEEN 19 PRECEDING AND CURRENT ROW) AS avg_20d_volume
  FROM
    `mgmt599-ryansplitstone-lab1b.lab2_nvda_stock.lab2_nvda_stock_table`
)
SELECT
  Date,
  Close,
  Volume,
  daily_return,
  avg_20d_return,
  stddev_20d_return,
  avg_20d_volume,
  -- Price anomalies (beyond 3 standard deviations)
  CASE
    WHEN ABS(daily_return - avg_20d_return) > 3 * stddev_20d_return THEN 'PRICE_ANOMALY'
    ELSE 'NORMAL'
  END AS price_anomaly_flag,
  -- Volume anomalies (3x average volume)
  CASE
    WHEN Volume > 3 * avg_20d_volume THEN 'VOLUME_ANOMALY'
    ELSE 'NORMAL'
  END AS volume_anomaly_flag
FROM
  price_stats
WHERE
  stddev_20d_return IS NOT NULL
  AND avg_20d_volume IS NOT NULL
ORDER BY
  Date DESC;
