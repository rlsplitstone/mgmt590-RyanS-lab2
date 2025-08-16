# NVIDIA Stock Analysis Pipeline Documentation

## Overview
This document provides a comprehensive overview of the data pipeline created to analyze NVIDIA stock data. The pipeline extracts historical stock data from Google Cloud Storage, processes it using Dataflow, and loads it into BigQuery for analysis.

## Pipeline Architecture

```
[Google Cloud Storage] → [Dataflow] → [BigQuery] → [Analysis Notebooks]
```

### Components:
1. **Source**: Google Cloud Storage bucket `lab2_nvda_stock` containing `NVidia_stock_history.csv`
2. **Processing**: Dataflow pipeline with Apache Beam transformations
3. **Destination**: BigQuery table `mgmt599-ryansplitstone-lab1b.lab2_nvda_stock.lab2_nvda_stock_table`
4. **Analysis**: Jupyter notebooks with BigQuery integration and Gemini API for SQL generation

## Pipeline Configuration

### Google Cloud Storage
- **Bucket**: `lab2_nvda_stock`
- **File**: `NVidia_stock_history.csv`
- **Format**: CSV with headers (Date, Open, High, Low, Close, Adj Close, Volume)
- **Access**: Project service account with Storage Object Viewer role

### Dataflow Pipeline
- **Pipeline Name**: NVIDIA-Stock-Analysis-Pipeline
- **Region**: us-central1
- **Machine Type**: n1-standard-2
- **Job Type**: Batch
- **Transformations**:
  - Parse CSV data
  - Convert string dates to DATE format
  - Convert string prices to FLOAT
  - Convert volume to INTEGER
  - Apply schema validation
  - Write to BigQuery

### BigQuery
- **Project**: `mgmt599-ryansplitstone-lab1b`
- **Dataset**: `lab2_nvda_stock`
- **Table**: `lab2_nvda_stock_table`
- **Schema**:
  - Date (DATE)
  - Open (FLOAT)
  - High (FLOAT)
  - Low (FLOAT)
  - Close (FLOAT)
  - Adj_Close (FLOAT)
  - Volume (INTEGER)

### Cloud Scheduler (Optional)
- **Job Name**: NVIDIA-Stock-Daily-Update
- **Schedule**: 0 1 * * * (Daily at 1:00 AM UTC)
- **Target**: Dataflow pipeline template
- **Parameters**: Templated for source and destination

## Pipeline Execution

### Running the Pipeline
1. Navigate to Dataflow in Google Cloud Console
2. Click "Create job from template"
3. Select "Text Files on Cloud Storage to BigQuery" template
4. Configure source and destination parameters
5. Specify machine type and region
6. Click "Run job"

### Monitoring and Troubleshooting
- View job status in Dataflow console
- Check execution graph for bottlenecks or errors
- Verify record counts match between source and destination
- Inspect job logs for warnings or errors
- Set up alerts for failed jobs

## Data Quality Checks
The pipeline implements several data quality checks:

1. **Schema Validation**: Ensures all fields match expected types
2. **Completeness Check**: Verifies no missing values in critical fields
3. **Range Validation**: Confirms prices are within reasonable ranges
4. **Business Rules**: Validates High ≥ Low, Close between High and Low
5. **Date Continuity**: Checks for missing trading days

## Maintenance and Operations

### Regular Maintenance Tasks
- Update source data in GCS (daily/weekly)
- Monitor pipeline performance and costs
- Review and optimize BigQuery queries
- Check for data quality issues
- Update documentation as pipeline evolves

### Disaster Recovery
- Source data backed up in multiple regions
- Pipeline template stored for quick redeployment
- BigQuery table has time travel capability (7 days)
- Documentation maintained in version control

## Costs and Resource Utilization
- **Dataflow**: ~$0.10 per job run
- **BigQuery Storage**: ~$0.10 per month
- **Query Processing**: Minimal (covered by free tier)
- **Total Monthly Cost**: ~$2-$5 (depends on frequency)

## Future Enhancements
1. Implement streaming data ingestion for real-time updates
2. Add data quality dashboard with metrics
3. Integrate machine learning models for price prediction
4. Expand to analyze multiple stocks/assets
5. Add anomaly detection and alerting

---

*This documentation was last updated on August 15, 2025.*
