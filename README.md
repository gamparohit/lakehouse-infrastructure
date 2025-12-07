# Lakehouse Infrastructure

Modern data lakehouse infrastructure deployed on Kubernetes with PostgreSQL, MinIO, Redis, Airflow, DuckDB, and Superset.

## Quick Start

### Local Deployment (16GB RAM)

```bash
cd lakehouse-infrastructure
./scripts/deploy-local.sh
```

This deploys all components **without resource limits** optimized for 16GB RAM systems.

### Production Deployment (32GB+ RAM)

```bash
cd lakehouse-infrastructure  
./scripts/deploy-all.sh
```

Uses resource limits and multiple replicas for production workloads.

---

## Architecture

### Components

| Component | Purpose | Port |
|-----------|---------|------|
| **PostgreSQL** | Metadata database (airflow, duckdb_catalog, superset schemas) | 5432 |
| **MinIO** | S3-compatible object storage (bronze, silver, gold buckets) | 9000/9001 |
| **Redis** | Shared cache for Airflow and Superset | 6379 |
| **Airflow** | Workflow orchestration with KubernetesExecutor | 8080 |
| **DuckDB Compute** | Query engine service | 8000 |
| **Superset** | BI and visualization | 8088 |

### Data Flow

```
Source Systems
    ↓
Airflow (Data Ingestion)
    ↓
Bronze Layer (MinIO - Raw Data)
    ↓
dbt + DuckDB (Transformations)
    ↓
Silver Layer (MinIO - Cleansed Data)
    ↓
dbt + DuckDB (Aggregations)
    ↓
Gold Layer (MinIO - Business-Ready Data)
    ↓
Superset BI / Analytics
```

---

## Access Services

### Port Forwarding

```bash
# Superset BI
kubectl port-forward svc/lakehouse-superset 8088:8088 -n lakehouse
# http://localhost:8088 (admin/admin)

# Airflow
kubectl port-forward svc/lakehouse-airflow-webserver 8080:8080 -n lakehouse
# http://localhost:8080 (admin/admin)

# MinIO Console
kubectl port-forward svc/lakehouse-minio-console 9001:9001 -n lakehouse
# http://localhost:9001 (minioadmin/minioadmin123)

# DuckDB Compute API
kubectl port-forward svc/duckdb-compute 8000:8000 -n lakehouse
# http://localhost:8000/health
```

### Default Credentials

| Service | Username | Password |
|---------|----------|----------|
| Superset | admin | admin |
| Airflow | admin | admin |
| MinIO | minioadmin | minioadmin123 |
| PostgreSQL | postgres | postgres |

**⚠️ Change these in production!**

---

## Configuration

### Local vs Production

The infrastructure supports two deployment modes:

**Local Mode** (`deploy-local.sh`):
- No CPU/memory resource limits
- Single replica for Superset
- Disabled Superset async workers
- Optimized for 16GB RAM

**Production Mode** (`deploy-all.sh`):
- Full resource requests/limits
- Multiple replicas where appropriate
- All features enabled

### File Structure

```
lakehouse-infrastructure/
├── README.md                    # This file
├── scripts/
│   ├── deploy-all.sh           # Production deployment
│   ├── deploy-local.sh         # Local deployment (16GB RAM)
│   └── cleanup.sh              # Remove all resources
├── postgres/
│   ├── values.yaml             # Base config
│   └── values-local.yaml       # Local overrides
├── minio/
│   ├── values.yaml
│   └── values-local.yaml
├── redis/
│   ├── values.yaml
│   └── values-local.yaml
├── airflow/
│   ├── values.yaml
│   ├── values-local.yaml
│   └── Dockerfile              # Custom image with dbt, DuckDB
├── superset/
│   ├── values.yaml
│   └── values-local.yaml
├── duckdb-compute/
│   └── deployment.yaml
└── values-shared.yaml          # Shared configuration
```

---

## Common Tasks

### Check Status

```bash
kubectl get pods -n lakehouse
kubectl get pvc -n lakehouse
kubectl top pods -n lakehouse  # Resource usage
```

### View Logs

```bash
kubectl logs -f <pod-name> -n lakehouse
kubectl logs lakehouse-airflow-scheduler-xxx -n lakehouse -c scheduler
```

### Restart Component

```bash
kubectl rollout restart deployment lakehouse-airflow-webserver -n lakehouse
```

### Clean Up

```bash
./scripts/cleanup.sh
# Optionally delete PVCs to remove data:
# kubectl delete pvc --all -n lakehouse
```

---

## Airflow Configuration

### DAGs Repository

DAGs are synced from GitHub every 60 seconds:
- **Repository**: `https://github.com/gamparohit/lakehouse-data.git`
- **Branch**: `main`
- **Path**: `airflow/dags`

To disable git-sync, edit `airflow/values.yaml`:

```yaml
dags:
  gitSync:
    enabled: false
```

### Database & Migrations

Airflow automatically:
- Initializes the PostgreSQL database (airflow schema)
- Runs migrations on deployment
- Creates admin user

### Custom Airflow Image

The Dockerfile includes:
- dbt-core & dbt-duckdb
- DuckDB with S3 support
- Soda Core for data quality
- Apache Airflow providers (Amazon, etc.)

Build and push your custom image:

```bash
cd airflow
docker build -t your-registry/lakehouse-airflow:latest .
docker push your-registry/lakehouse-airflow:latest
```

Then update `airflow/values.yaml`:

```yaml
images:
  airflow:
    repository: your-registry/lakehouse-airflow
    tag: latest
```

---

## PostgreSQL

### Schemas

- **airflow**: Airflow metadata
- **duckdb_catalog**: DuckDB catalog information
- **superset**: Superset metadata

### Connection

```bash
kubectl exec -it lakehouse-postgres-postgresql-0 -n lakehouse -- psql -U postgres
```

Or use connection string:
```
postgresql://postgres:postgres@lakehouse-postgres-postgresql:5432/postgres
```

---

## MinIO

### Buckets

- **bronze**: Raw, immutable data from sources
- **silver**: Cleansed, validated, deduplicated data
- **gold**: Business-ready aggregates and dimensions
- **airflow-logs**: Airflow remote logging

### S3 Configuration

For Airflow/DuckDB to access MinIO:

```python
# Airflow connection
AWS_ACCESS_KEY_ID=lakehouse
AWS_SECRET_ACCESS_KEY=lakehouse123
AWS_ENDPOINT_URL=http://lakehouse-minio:9000
```

---

## Superset

### DuckDB Connection

Configure Superset to query DuckDB against MinIO:

1. Access Superset UI
2. Settings → Database Connections → + Database
3. **SQLAlchemy URI**: 
   ```
   duckdb:////tmp/lakehouse.duckdb
   ```

For advanced DuckDB configuration with S3, see the Superset UI advanced settings to add:

```sql
SET s3_endpoint='lakehouse-minio:9000';
SET s3_access_key_id='lakehouse';
SET s3_secret_access_key='lakehouse123';
SET s3_use_ssl=false;
```

---

## Troubleshooting

### Pods Not Starting

**Check events:**
```bash
kubectl describe pod <pod-name> -n lakehouse
kubectl get events -n lakehouse --sort-by='.lastTimestamp'
```

**Common issues:**
- PVC not binding (check StorageClass: should be `local-path`)
- Image pull errors (check image names and registry access)
- Init containers failing (check logs)

### Resource Constraints

If running out of memory on 16GB system:

1. Ensure using `deploy-local.sh` (no resource limits)
2. Close other applications
3. Consider deploying only essential services first

### Airflow DAG Issues

**DAG not appearing:**
```bash
kubectl logs lakehouse-airflow-scheduler-xxx -n lakehouse -c git-sync
```

**Broken DAG:**
- Check DAG Python syntax
- Verify required packages are in Airflow image
- Check Airflow scheduler logs

**Module not found:**
- Add missing package to `airflow/Dockerfile`
- Rebuild and redeploy custom image

### Database Connection Issues

**Test PostgreSQL:**
```bash
kubectl exec -it lakehouse-postgres-postgresql-0 -n lakehouse -- \
  psql -U postgres -c "SELECT schema_name FROM information_schema.schemata;"
```

**Reset Airflow database:**
```bash
kubectl exec -it lakehouse-postgres-postgresql-0 -n lakehouse -- \
  psql -U postgres -c "DROP SCHEMA airflow CASCADE; CREATE SCHEMA airflow;"
# Then delete and redeploy Airflow
```

---

## ARM64 / Apple Silicon Notes

This deployment works on ARM64 (M1/M2/M3 Macs) using OrbStack or Docker Desktop.

**Images used:**
- PostgreSQL: `postgres:16` (Debian-based, AMD64 via Rosetta)
- Redis: `redis:7.2` (standard image, AMD64 via Rosetta)
- MinIO: Official multi-arch image
- Airflow: `apache/airflow:2.8.0-python3.11`

**Performance:** Rosetta provides ~80-90% native performance, sufficient for development.

---

## Customization

### Modify Resource Limits

Edit individual `values-local.yaml` files:

```yaml
# Example: postgres/values-local.yaml
postgresql:
  primary:
    resources:
      requests:
        memory: "512Mi"
      limits:
        memory: "1Gi"
```

### Change Storage Size

Edit `values.yaml` for each component:

```yaml
persistence:
  size: 20Gi  # Increase from 10Gi
```

### Add Environment Variables

In `airflow/values.yaml`:

```yaml
env:
  - name: MY_CUSTOM_VAR
    value: "custom_value"
```

---

## Development Workflow

1. **Deploy infrastructure**: `./scripts/deploy-local.sh`
2. **Develop DAGs**: Push to GitHub repo
3. **Auto-sync**: Airflow syncs DAGs every 60s
4. **Test DAGs**: Trigger from Airflow UI
5. **Build dashboards**: Create in Superset
6. **Iterate**: Update DAGs, test, refine

---

## Production Considerations

Before deploying to production:

1. **Change all default passwords**
2. **Use Kubernetes Secrets** for sensitive values
3. **Enable TLS/SSL** for all services
4. **Configure backup** for PostgreSQL and MinIO
5. **Set up monitoring** (Prometheus/Grafana)
6. **Use external PostgreSQL** instead of embedded
7. **Configure autoscaling** for Airflow workers
8. **Enable authentication** for MinIO buckets
9. **Set resource limits** appropriately
10. **Configure ingress** for external access

---

## License

MIT

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Submit a pull request

## Support

For issues or questions:
- GitHub Issues: [your-repo/issues]
- Documentation: This README
