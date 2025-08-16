# MGMT 590 - Lab 2: NVIDIA Stock Analysis Pipeline

## Project Overview
This repository contains a comprehensive data pipeline and analysis for NVIDIA stock data. The pipeline extracts historical stock data from Google Cloud Storage, processes it using Dataflow, and loads it into BigQuery for advanced SQL analysis.

## Repository Structure

```
├── screenshots/              # Pipeline setup and execution screenshots
│   ├── existing_tables.png   # BigQuery tables configuration
│   ├── dataflow_config.png   # Dataflow job configuration
│   ├── pipeline_running.png  # Running pipeline graph view
│   ├── pipeline_complete.png # Successful pipeline completion
│   └── scheduler_setup.png   # Cloud Scheduler configuration
├── documentation/            # Project documentation
│   ├── pipeline_documentation.md   # Pipeline architecture and setup
│   ├── sql_analysis_results.md     # SQL analysis findings
│   └── pipeline_dive_analysis.md   # DIVE framework analysis
├── queries/                  # SQL queries for analysis
│   ├── time_series_analysis.sql    # Time series decomposition
│   ├── cohort_analysis.sql         # Cohort analysis
│   └── market_basket_analysis.sql  # Market basket analysis
└── lab2_summary.md           # Project summary and key achievements
```

## Key Technical Achievements
1. Developed a GCP data pipeline integrating Cloud Storage, Dataflow, and BigQuery
2. Created SQL queries for advanced stock analysis including technical indicators
3. Implemented the DIVE analysis framework to evaluate pipeline effectiveness
4. Generated insights from time series, cohort, and market basket analysis

## Analysis Categories
1. **Time Series Analysis**: Trend identification, seasonality patterns, and anomaly detection
2. **Technical Indicators**: RSI, MACD, Bollinger Bands calculations and signal generation
3. **Trading Patterns**: Candlestick patterns, chart formations, and volume profile analysis

## Business Insights
- Anomaly detection identified unusual price movements correlated with company announcements
- Monthly trading pattern analysis revealed consistent seasonality
- Technical indicator combinations provided more reliable trading signals than single indicators

## Technologies Used
- Google Cloud Storage
- Google Cloud Dataflow
- Google BigQuery
- Jupyter Notebooks
- Python (pandas, matplotlib)
- SQL

## Documentation
For detailed information, please refer to the documentation folder and the lab2_summary.md file.
