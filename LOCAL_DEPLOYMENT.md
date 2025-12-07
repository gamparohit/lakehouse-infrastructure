# Local Deployment Guide (16GB RAM)

This guide explains how to deploy the lakehouse infrastructure on local development machines with limited resources (16GB RAM).

## Problem

The standard deployment (`deploy-all.sh`) includes resource requests and limits that total:
- **Memory requests**: ~4GB
- **Memory limits**: ~8GB  
- **Plus**: Superset with 2 replicas and async workers

This can overwhelm systems with only 16GB RAM, causing:
- Pod scheduling failures
- OOM (Out of Memory) kills
- Slow system performance

## Solution

Use **local deployment mode** which:
- ✅ Removes all CPU/memory resource requests and limits
- ✅ Reduces Superset to 1 replica (from 2)
- ✅ Disables Superset async workers (from 2 workers)
- ✅ Disables Superset Celery beat

## Files Created

### Per-Component Override Files

Each component has a `values-local.yaml` file that overrides resource settings:

- [`postgres/values-local.yaml`](file:///Users/gampa/Code/lakehouse/lakehouse-infrastructure/postgres/values-local.yaml) - No resource limits
- [`minio/values-local.yaml`](file:///Users/gampa/Code/lakehouse/lakehouse-infrastructure/minio/values-local.yaml) - No resource limits
- [`redis/values-local.yaml`](file:///Users/gampa/Code/lakehouse/lakehouse-infrastructure/redis/values-local.yaml) - No resource limits
- [`airflow/values-local.yaml`](file:///Users/gampa/Code/lakehouse/lakehouse-infrastructure/airflow/values-local.yaml) - No resource limits
- [`superset/values-local.yaml`](file:///Users/gampa/Code/lakehouse/lakehouse-infrastructure/superset/values-local.yaml) - Single replica, no workers

### Local Deployment Script

- [`scripts/deploy-local.sh`](file:///Users/gampa/Code/lakehouse/lakehouse-infrastructure/scripts/deploy-local.sh) - Uses all `-f values-local.yaml` overrides

## Usage

### Local Deployment (16GB RAM)

```bash
cd lakehouse-infrastructure
./scripts/deploy-local.sh
```

This automatically applies local overrides to all components.

### Production Deployment

```bash
cd lakehouse-infrastructure
./scripts/deploy-all.sh
```

Uses standard `values.yaml` with proper resource limits.

## How It Works

Helm supports merging multiple values files. The local script uses:

```bash
helm upgrade --install lakehouse-postgres . \
  -f values.yaml \         # Base configuration
  -f values-local.yaml \   # Local overrides (applied last, takes precedence)
  --wait
```

The `-f values-local.yaml` file overrides resource settings from `values.yaml`.

## Resource Comparison

| Component | Standard (values.yaml) | Local (values-local.yaml) |
|-----------|------------------------|---------------------------|
| **PostgreSQL** | 1Gi request, 2Gi limit | No limits |
| **MinIO** | 512Mi request, 1Gi limit | No limits |
| **Redis** | 256Mi request, 512Mi limit | No limits |
| **Airflow Web** | 512Mi request, 1Gi limit | No limits |
| **Airflow Scheduler** | 512Mi request, 1Gi limit | No limits |
| **Superset** | 1Gi request, 2Gi limit, 2 replicas | No limits, 1 replica |
| **Superset Workers** | 512Mi × 2 workers | Disabled |
| **Superset Beat** | 256Mi request | Disabled |

## Monitoring Resource Usage

After deployment, check actual resource usage:

```bash
# Check pod resource usage
kubectl top pods -n lakehouse

# Check node resource usage
kubectl top nodes

# Detailed pod information
kubectl describe pods -n lakehouse
```

## Switching Between Modes

### From Standard to Local

```bash
# Redeploy with local values
./scripts/deploy-local.sh
```

### From Local to Production

```bash
# Clean up local deployment
./scripts/cleanup.sh

# Deploy with production values
./scripts/deploy-all.sh
```

## Customization

To further reduce resource usage, edit `values-local.yaml` files:

```yaml
# Example: Reduce PostgreSQL storage
postgresql:
  primary:
    persistence:
      size: 5Gi  # Down from 10Gi
    resources: {}
```

## Recommendations

For **16GB RAM systems**:
- ✅ **Use**: `deploy-local.sh` 
- ✅ **Monitor**: Resource usage with `kubectl top`
- ⚠️ **Consider**: Closing other applications during deployment
- ⚠️ **Note**: First deployment will pull images (slower)

For **32GB+ RAM systems**:
- ✅ **Use**: `deploy-all.sh` (recommended)
- ✅ **Benefit**: Resource limits prevent runaway containers

## Troubleshooting

### Issue: Pods still pending

**Check**:
```bash
kubectl describe pod <pod-name> -n lakehouse
```

**Common causes**:
- Insufficient node resources
- Image pull errors
- Storage issues

### Issue: System running slow

**Reduce components**:
- Deploy only essential services (PostgreSQL, MinIO)
- Skip Superset initially
- Comment out services in `deploy-local.sh`

### Issue: Want to set minimal resource limits

Edit individual `values-local.yaml` files:

```yaml
# Set minimal limits instead of none
resources:
  requests:
    memory: "128Mi"
    cpu: "100m"
  limits:
    memory: "512Mi"
    cpu: "500m"
```
