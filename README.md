# Lakehouse Infrastructure

Infrastructure-as-Code for deploying a production-ready lakehouse on Kubernetes using Helm charts.

## Architecture Overview

This repository contains Helm charts and configuration for:

- **PostgreSQL**: Shared metadata database with separate schemas
  - `airflow` schema: Airflow metadata
  - `airbyte` schema: Airbyte metadata
  - `duckdb_catalog` schema: Optional DuckDB catalog
  
- **MinIO**: S3-compatible object storage for medallion architecture
  - `bronze` bucket: Raw data from sources
  - `silver` bucket: Cleansed and conformed data
  - `gold` bucket: Business-ready aggregates
  
- **Apache Airflow**: Workflow orchestration with KubernetesExecutor
  - Custom image with dbt, DuckDB, Soda Core
  - Auto-scaling via Kubernetes
  
- **Airbyte**: Change Data Capture (CDC) and data ingestion
  - Syncs to MinIO Bronze layer

## Prerequisites

- Kubernetes cluster (1.24+)
- Helm 3.12+
- kubectl configured to access your cluster
- Docker (for building custom Airflow image)

## Quick Start

### 1. Deploy Infrastructure

```bash
# Deploy all components in correct order
./scripts/deploy-all.sh
```

### 2. Access Services

```bash
# Get Airflow admin password
kubectl get secret airflow-webserver-secret -n lakehouse -o jsonpath="{.data.admin-password}" | base64 -d

# Port-forward to Airflow UI
kubectl port-forward svc/airflow-webserver 8080:8080 -n lakehouse

# Port-forward to Airbyte UI
kubectl port-forward svc/airbyte-webapp-svc 8000:80 -n lakehouse

# Port-forward to MinIO Console
kubectl port-forward svc/minio-console 9001:9001 -n lakehouse
```

### 3. Verify Deployment

```bash
# Check all pods are running
kubectl get pods -n lakehouse

# Check Postgres schemas
kubectl exec -it deployment/postgres -n lakehouse -- psql -U postgres -c "\dn"
```

## Directory Structure

```
lakehouse-infrastructure/
├── README.md
├── values-shared.yaml           # Shared configuration values
├── postgres/                    # PostgreSQL Helm chart
│   ├── Chart.yaml
│   ├── values.yaml
│   └── init-scripts/
│       └── 01-init-schemas.sql
├── minio/                       # MinIO Helm chart
│   ├── Chart.yaml
│   └── values.yaml
├── airflow/                     # Airflow Helm chart
│   ├── Chart.yaml
│   ├── values.yaml
│   └── Dockerfile               # Custom Airflow image
├── airbyte/                     # Airbyte Helm chart
│   ├── Chart.yaml
│   └── values.yaml
└── scripts/
    ├── deploy-all.sh
    └── cleanup.sh
```

## Component Details

### PostgreSQL
Single PostgreSQL instance with schema isolation for different services. This reduces operational overhead compared to running multiple database instances.

### MinIO
S3-compatible storage implementing the medallion architecture:
- **Bronze**: Raw, immutable data from sources
- **Silver**: Cleansed, validated, deduplicated data
- **Gold**: Business-ready aggregates and dimensions

### Airflow
Uses KubernetesExecutor for auto-scaling compute:
- Each task runs in its own pod
- Custom image includes dbt, DuckDB, Soda
- DAGs sync from `lakehouse-data` git repository

### DuckDB Compute
DuckDB runs embedded within Airflow task pods:
- Reads/writes Parquet files from MinIO
- Scales horizontally via Kubernetes
- No separate DuckDB server needed

## Customization

Edit `values-shared.yaml` to customize:
- Resource limits
- Storage sizes
- Passwords and secrets
- Git repository URL for DAGs

## Cleanup

To remove all deployments:

```bash
./scripts/cleanup.sh
```

## Next Steps

After deploying infrastructure:
1. Configure Airbyte connections in the UI or via Octavia CLI
2. Deploy DAGs from the `lakehouse-data` repository
3. Monitor pipeline execution in Airflow UI
