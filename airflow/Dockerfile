# Custom Airflow image with dbt, DuckDB, and Soda Core
# Extends the official Apache Airflow image

FROM apache/airflow:2.8.0-python3.11

USER root

# Install system dependencies if needed
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
    gcc \
    g++ \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

USER airflow

# Install Python packages for lakehouse
RUN pip install --no-cache-dir \
    # DuckDB and S3 support
    duckdb==0.9.2 \
    # dbt with DuckDB adapter
    dbt-core==1.7.4 \
    dbt-duckdb==1.7.1 \
    # Soda Core for data quality
    soda-core==3.3.0 \
    soda-core-duckdb==3.3.0 \
    # Airflow providers
    apache-airflow-providers-airbyte==3.5.0 \
    apache-airflow-providers-amazon==8.14.0 \
    # Additional utilities
    boto3==1.34.14 \
    pandas==2.1.4 \
    pyarrow==14.0.2 \
    # For working with Parquet files
    fastparquet==2023.10.1

# Create dbt profiles directory
RUN mkdir -p /home/airflow/.dbt

# Set working directory
WORKDIR /opt/airflow

# Verify installations
RUN dbt --version && \
    duckdb --version && \
    python -c "import soda.core; print('Soda Core installed')"
