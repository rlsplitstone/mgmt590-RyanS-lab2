-- Cohort Analysis for NVIDIA Stock
-- Dataset: lab2_nvda_stock
-- Table: lab2_nvda_stock_table

-- 1. Define Monthly Cohorts Based on Price Entry Points
WITH price_levels AS (
  SELECT
    Date,
    Close,
    EXTRACT(YEAR FROM Date) AS year,
    EXTRACT(MONTH FROM Date) AS month,
    -- Define price ranges for cohorts
    CASE
      WHEN Close < 100 THEN 'Under_100'
      WHEN Close BETWEEN 100 AND 200 THEN '100_to_200'
      WHEN Close BETWEEN 200 AND 300 THEN '200_to_300'
      WHEN Close BETWEEN 300 AND 400 THEN '300_to_400'
      WHEN Close BETWEEN 400 AND 500 THEN '400_to_500'
      WHEN Close > 500 THEN 'Over_500'
    END AS price_cohort,
    -- Find local minimums (potential entry points)
    CASE
      WHEN Close < LAG(Close) OVER(ORDER BY Date)
        AND Close < LEAD(Close) OVER(ORDER BY Date)
      THEN 'Local_Min'
      ELSE 'Not_Min'
    END AS price_pattern
  FROM
    `mgmt599-ryansplitstone-lab1b.lab2_nvda_stock.lab2_nvda_stock_table`
),

-- Create cohorts based on "entry months" (months with local minimums)
entry_months AS (
  SELECT
    year,
    month,
    CONCAT(CAST(year AS STRING), '-', LPAD(CAST(month AS STRING), 2, '0')) AS cohort_month
  FROM
    price_levels
  WHERE
    price_pattern = 'Local_Min'
  GROUP BY
    year, month
  HAVING
    COUNT(*) > 1
),

-- Assign cohorts to all trading days
cohort_assignments AS (
  SELECT
    pl.Date,
    pl.Close,
    pl.year,
    pl.month,
    pl.price_cohort,
    em.cohort_month,
    DATE_DIFF(DATE(pl.year, pl.month, 1), DATE(em.year, em.month, 1), MONTH) AS months_since_entry
  FROM
    price_levels pl
  CROSS JOIN
    entry_months em
  WHERE
    DATE(pl.year, pl.month, 1) >= DATE(em.year, em.month, 1)
)

-- Calculate performance by cohort and time since entry
SELECT
  cohort_month,
  months_since_entry,
  COUNT(*) AS trading_days,
  AVG(Close) AS avg_price,
  MIN(Close) AS min_price,
  MAX(Close) AS max_price,
  -- Calculate cohort performance compared to entry
  (MAX(CASE WHEN months_since_entry = 0 THEN Close END) OVER (PARTITION BY cohort_month)) AS entry_price,
  AVG(Close) / (MAX(CASE WHEN months_since_entry = 0 THEN Close END) OVER (PARTITION BY cohort_month)) - 1 AS return_since_entry
FROM
  cohort_assignments
WHERE
  cohort_month IS NOT NULL
GROUP BY
  cohort_month, months_since_entry
ORDER BY
  cohort_month, months_since_entry;

-- 2. Price Movement Cohort Analysis
WITH price_movements AS (
  SELECT
    Date,
    Close,
    LAG(Close) OVER(ORDER BY Date) AS prev_close,
    (Close - LAG(Close) OVER(ORDER BY Date)) / LAG(Close) OVER(ORDER BY Date) AS daily_return,
    -- Classify daily returns
    CASE
      WHEN (Close - LAG(Close) OVER(ORDER BY Date)) / LAG(Close) OVER(ORDER BY Date) > 0.05 THEN 'Strong_Up'
      WHEN (Close - LAG(Close) OVER(ORDER BY Date)) / LAG(Close) OVER(ORDER BY Date) BETWEEN 0.01 AND 0.05 THEN 'Moderate_Up'
      WHEN (Close - LAG(Close) OVER(ORDER BY Date)) / LAG(Close) OVER(ORDER BY Date) BETWEEN -0.01 AND 0.01 THEN 'Flat'
      WHEN (Close - LAG(Close) OVER(ORDER BY Date)) / LAG(Close) OVER(ORDER BY Date) BETWEEN -0.05 AND -0.01 THEN 'Moderate_Down'
      WHEN (Close - LAG(Close) OVER(ORDER BY Date)) / LAG(Close) OVER(ORDER BY Date) < -0.05 THEN 'Strong_Down'
      ELSE NULL
    END AS daily_movement
  FROM
    `mgmt599-ryansplitstone-lab1b.lab2_nvda_stock.lab2_nvda_stock_table`
),

-- Forward returns for each day
forward_returns AS (
  SELECT
    Date,
    daily_movement,
    Close,
    LEAD(Close, 1) OVER(ORDER BY Date) / Close - 1 AS next_1d_return,
    LEAD(Close, 5) OVER(ORDER BY Date) / Close - 1 AS next_5d_return,
    LEAD(Close, 20) OVER(ORDER BY Date) / Close - 1 AS next_20d_return,
    LEAD(Close, 60) OVER(ORDER BY Date) / Close - 1 AS next_60d_return
  FROM
    price_movements
  WHERE
    daily_movement IS NOT NULL
)

-- Analyze performance by movement cohort
SELECT
  daily_movement AS cohort,
  COUNT(*) AS occurrences,
  -- 1-day forward returns
  AVG(next_1d_return) AS avg_1d_return,
  APPROX_QUANTILES(next_1d_return, 100)[OFFSET(50)] AS median_1d_return,
  -- 5-day forward returns
  AVG(next_5d_return) AS avg_5d_return,
  APPROX_QUANTILES(next_5d_return, 100)[OFFSET(50)] AS median_5d_return,
  -- 20-day forward returns
  AVG(next_20d_return) AS avg_20d_return,
  APPROX_QUANTILES(next_20d_return, 100)[OFFSET(50)] AS median_20d_return,
  -- 60-day forward returns
  AVG(next_60d_return) AS avg_60d_return,
  APPROX_QUANTILES(next_60d_return, 100)[OFFSET(50)] AS median_60d_return,
  -- Probability of positive returns
  COUNTIF(next_1d_return > 0) / COUNT(*) AS prob_positive_1d,
  COUNTIF(next_5d_return > 0) / COUNT(*) AS prob_positive_5d,
  COUNTIF(next_20d_return > 0) / COUNT(*) AS prob_positive_20d,
  COUNTIF(next_60d_return > 0) / COUNT(*) AS prob_positive_60d
FROM
  forward_returns
GROUP BY
  daily_movement
ORDER BY
  CASE
    WHEN daily_movement = 'Strong_Up' THEN 1
    WHEN daily_movement = 'Moderate_Up' THEN 2
    WHEN daily_movement = 'Flat' THEN 3
    WHEN daily_movement = 'Moderate_Down' THEN 4
    WHEN daily_movement = 'Strong_Down' THEN 5
  END;

-- 3. Volume-Based Cohort Analysis
WITH volume_cohorts AS (
  SELECT
    Date,
    Close,
    Volume,
    AVG(Volume) OVER(ORDER BY Date ROWS BETWEEN 19 PRECEDING AND CURRENT ROW) AS avg_20d_volume,
    -- Classify volume relative to recent average
    CASE
      WHEN Volume > 2 * AVG(Volume) OVER(ORDER BY Date ROWS BETWEEN 19 PRECEDING AND CURRENT ROW) THEN 'High_Volume'
      WHEN Volume < 0.5 * AVG(Volume) OVER(ORDER BY Date ROWS BETWEEN 19 PRECEDING AND CURRENT ROW) THEN 'Low_Volume'
      ELSE 'Normal_Volume'
    END AS volume_cohort
  FROM
    `mgmt599-ryansplitstone-lab1b.lab2_nvda_stock.lab2_nvda_stock_table`
  WHERE
    Volume > 0
),

-- Calculate forward returns
volume_forward_returns AS (
  SELECT
    Date,
    volume_cohort,
    Close,
    LEAD(Close, 1) OVER(ORDER BY Date) / Close - 1 AS next_1d_return,
    LEAD(Close, 5) OVER(ORDER BY Date) / Close - 1 AS next_5d_return,
    LEAD(Close, 20) OVER(ORDER BY Date) / Close - 1 AS next_20d_return
  FROM
    volume_cohorts
  WHERE
    avg_20d_volume IS NOT NULL
)

-- Analyze performance by volume cohort
SELECT
  volume_cohort,
  COUNT(*) AS occurrences,
  -- Forward returns
  AVG(next_1d_return) AS avg_1d_return,
  AVG(next_5d_return) AS avg_5d_return,
  AVG(next_20d_return) AS avg_20d_return,
  -- Volatility of returns
  STDDEV(next_1d_return) AS stddev_1d_return,
  STDDEV(next_5d_return) AS stddev_5d_return,
  STDDEV(next_20d_return) AS stddev_20d_return,
  -- Probability of positive returns
  COUNTIF(next_1d_return > 0) / COUNT(*) AS prob_positive_1d,
  COUNTIF(next_5d_return > 0) / COUNT(*) AS prob_positive_5d,
  COUNTIF(next_20d_return > 0) / COUNT(*) AS prob_positive_20d
FROM
  volume_forward_returns
WHERE
  next_20d_return IS NOT NULL
GROUP BY
  volume_cohort
ORDER BY
  CASE
    WHEN volume_cohort = 'High_Volume' THEN 1
    WHEN volume_cohort = 'Normal_Volume' THEN 2
    WHEN volume_cohort = 'Low_Volume' THEN 3
  END;
