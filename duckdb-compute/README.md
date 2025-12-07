# DuckDB Compute Service

REST API service for executing DuckDB queries against the MinIO data lake with on-demand pod scaling.

## Features

- **Sync Execution**: Fast in-process query execution for quick queries
- **Async Execution**: Kubernetes Job-based execution for heavy queries
- **MinIO Integration**: Pre-configured S3 access to Bronze/Silver/Gold layers
- **Auto-scaling**: HPA scales from 2-10 pods based on CPU/memory
- **Job Management**: Create and monitor query jobs via REST API

## Architecture

```
┌─────────────────────────────────────────────┐
│           Apache Superset                   │
│     (connects via REST API)                 │
└──────────────────┬──────────────────────────┘
                   │
                   ▼
┌──────────────────────────────────────────────┐
│     DuckDB Compute Service (Deployment)       │
│  ┌────────────────────────────────────┐      │
│  │   FastAPI REST API                 │      │
│  │   - /query (sync/async)            │      │
│  │   - /job/{id} (status)             │      │
│  └──────────────┬─────────────────────┘      │
│                 │                             │
│  ┌──────────────▼─────────────────────┐      │
│  │   DuckDB (in-process)              │      │
│  │   OR                               │      │
│  │   Kubernetes Job (heavy queries)   │      │
│  └──────────────┬─────────────────────┘      │
└─────────────────┼──────────────────────────┘
                  │
                  ▼
          ┌───────────────┐
          │ MinIO (S3)    │
          │ Parquet files │
          └───────────────┘
```

## API Endpoints

### POST /query
Execute a DuckDB query

**Request:**
```json
{
  "sql": "SELECT * FROM read_parquet('s3://gold/fact_orders/*.parquet') LIMIT 10",
  "mode": "sync",  // "sync" or "async"
  "timeout": 300,
  "max_rows": 10000
}
```

**Response (sync):**
```json
{
  "status": "success",
  "columns": ["order_id", "customer_id", "total_amount"],
  "data": [[1, 100, 250.50], [2, 101, 399.99]],
  "row_count": 2,
  "execution_time": 0.45
}
```

**Response (async):**
```json
{
  "status": "submitted",
  "job_id": "duckdb-query-abc123-1701234567"
}
```

### GET /job/{job_id}
Get status of an async query job

**Response:**
```json
{
  "job_id": "duckdb-query-abc123-1701234567",
  "status": "running",  // "pending", "running", "completed", "failed"
  "start_time": "2024-12-01T02:30:00Z",
  "completion_time": null
}
```

### GET /health
Health check endpoint

## Deployment

### Build Docker Image

```bash
cd duckdb-compute
docker build -t lakehouse/duckdb-compute:latest .

# For ARM64 (Apple Silicon) with Rosetta:
docker build --platform linux/amd64 -t lakehouse/duckdb-compute:latest .
```

### Deploy to Kubernetes

```bash
kubectl apply -f deployment.yaml
```

### Verify Deployment

```bash
# Check pods
kubectl get pods -n lakehouse -l app=duckdb-compute

# Check service
kubectl get svc -n lakehouse duckdb-compute

# Test health endpoint
kubectl port-forward svc/duckdb-compute 8000:8000 -n lakehouse
curl http://localhost:8000/health
```

## Usage Examples

### Example 1: Sync Query (Quick)

```bash
curl -X POST http://localhost:8000/query \
  -H "Content-Type: application/json" \
  -d '{
    "sql": "SELECT COUNT(*) as total FROM read_parquet('\''s3://gold/fact_orders/*.parquet'\'')",
    "mode": "sync"
  }'
```

### Example 2: Async Query (Heavy)

```bash
# Submit query
RESPONSE=$(curl -X POST http://localhost:8000/query \
  -H "Content-Type: application/json" \
  -d '{
    "sql": "SELECT customer_id, SUM(total_amount) as revenue FROM read_parquet('\''s3://gold/fact_orders/*.parquet'\'') GROUP BY customer_id ORDER BY revenue DESC",
    "mode": "async",
    "timeout": 600
  }')

JOB_ID=$(echo $RESPONSE | jq -r '.job_id')

# Check status
curl http://localhost:8000/job/$JOB_ID
```

### Example 3: Query with Joins

```bash
curl -X POST http://localhost:8000/query \
  -H "Content-Type: application/json" \
  -d '{
    "sql": "SELECT o.order_id, c.customer_name, o.total_amount FROM read_parquet('\''s3://gold/fact_orders/*.parquet'\'') o JOIN read_parquet('\''s3://gold/dim_customers/*.parquet'\'') c ON o.customer_id = c.customer_id LIMIT 100",
    "mode": "sync",
    "max_rows": 100
  }'
```

## Integration with Superset

To connect Superset to the DuckDB Compute Service, you'll need to create a custom SQLAlchemy dialect or use the REST API directly through a custom connector.

### Option 1: Custom Database Connector (Recommended)

Create a custom Superset database connector that uses the DuckDB Compute REST API.

### Option 2: SQL Lab Proxy

Use a SQL proxy that translates PostgreSQL wire protocol to REST API calls.

### Option 3: Direct REST API

Use Superset's REST API data source feature (available in newer versions).

## Configuration

Environment variables:

| Variable | Default | Description |
|----------|---------|-------------|
| `MINIO_ENDPOINT` | `lakehouse-minio:9000` | MinIO S3 endpoint |
| `MINIO_ACCESS_KEY` | `lakehouse` | MinIO access key |
| `MINIO_SECRET_KEY` | `lakehouse123` | MinIO secret key |
| `MINIO_USE_SSL` | `false` | Use SSL for MinIO connection |
| `KUBERNETES_NAMESPACE` | `lakehouse` | Kubernetes namespace for jobs |

## Auto-scaling

The HPA configuration automatically scales pods based on:
- CPU: 70% utilization
- Memory: 80% utilization
- Min replicas: 2
- Max replicas: 10

## Resource Limits

**API Pods:**
- Requests: 512Mi memory, 250m CPU
- Limits: 1Gi memory, 500m CPU

**Query Jobs (async):**
- Requests: 1Gi memory, 500m CPU
- Limits: 2Gi memory, 1000m CPU

## Monitoring

View logs:
```bash
# API pods
kubectl logs -n lakehouse -l app=duckdb-compute --tail=100 -f

# Query jobs
kubectl logs -n lakehouse -l type=query-job --tail=100
```

## Security Considerations

1. **Authentication**: Add API key or OAuth authentication
2. **SQL Injection**: Validate and sanitize SQL queries
3. **Rate Limiting**: Implement rate limiting per client
4. **Resource Quotas**: Set namespace resource quotas
5. **Network Policies**: Restrict network access

## Troubleshooting

### Pod not starting
```bash
kubectl describe pod -n lakehouse -l app=duckdb-compute
```

### Query failing
```bash
# Check logs
kubectl logs -n lakehouse deployment/duckdb-compute

# Test MinIO connectivity
kubectl exec -it deployment/duckdb-compute -n lakehouse -- \
  python -c "import duckdb; con = duckdb.connect(':memory:'); con.execute('SELECT 1').show()"
```

### Job not creating
```bash
# Check RBAC permissions
kubectl auth can-i create jobs --as=system:serviceaccount:lakehouse:duckdb-compute -n lakehouse
```

## Future Enhancements

- [ ] Query caching with Redis
- [ ] Query result pagination
- [ ] Query cancellation support
- [ ] Authentication and authorization
- [ ] Query cost estimation
- [ ] Automatic query optimization
- [ ] Integration with MotherDuck
- [ ] Support for user-defined functions (UDFs)
