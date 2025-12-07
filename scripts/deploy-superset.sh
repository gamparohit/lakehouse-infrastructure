#!/bin/bash
# Deploy Apache Superset for Lakehouse BI
# Requires PostgreSQL and Redis to be running

set -e

NAMESPACE="lakehouse"
RELEASE_NAME="lakehouse-superset"

echo "=========================================="
echo "Deploying Apache Superset for Lakehouse"
echo "=========================================="

# Check if namespace exists
if ! kubectl get namespace $NAMESPACE &> /dev/null; then
    echo "Error: Namespace $NAMESPACE does not exist"
    exit 1
fi

# Verify PostgreSQL is running
echo "Verifying PostgreSQL..."
if ! kubectl get deployment lakehouse-postgres-postgresql -n $NAMESPACE &> /dev/null; then
    echo "Error: PostgreSQL is not deployed. Please deploy PostgreSQL first."
    exit 1
fi

# Verify Redis is running
echo "Verifying Redis..."
if ! kubectl get statefulset lakehouse-redis-master -n $NAMESPACE &> /dev/null; then
    echo "Error: Redis is not deployed. Please run ./deploy-redis.sh first."
    exit 1
fi

# Add Apache Superset Helm repository
echo "Adding Apache Superset Helm repository..."
helm repo add superset https://apache.github.io/superset
helm repo update

# Deploy Superset
echo "Deploying Superset..."
cd "$(dirname "$0")/.."

helm upgrade --install $RELEASE_NAME ./superset \
  --namespace $NAMESPACE \
  --create-namespace \
  --wait \
  --timeout 10m

echo ""
echo "=========================================="
echo "Superset Deployment Complete!"
echo "=========================================="

# Get Superset status
echo ""
echo "Superset Pods:"
kubectl get pods -n $NAMESPACE -l app.kubernetes.io/name=superset

echo ""
echo "Superset Service:"
kubectl get svc -n $NAMESPACE -l app.kubernetes.io/name=superset

echo ""
echo "=========================================="
echo "Access Information:"
echo "=========================================="
echo "Port-forward to access Superset UI:"
echo "kubectl port-forward svc/$RELEASE_NAME 8088:8088 -n $NAMESPACE"
echo ""
echo "Then open: http://localhost:8088"
echo ""
echo "Default credentials:"
echo "Username: admin"
echo "Password: admin"
echo ""
echo "⚠️  IMPORTANT: Change the default password in production!"
echo "=========================================="

echo ""
echo "Next Steps:"
echo "1. Port-forward to access Superset: kubectl port-forward svc/$RELEASE_NAME 8088:8088 -n $NAMESPACE"
echo "2. Login with admin/admin"
echo "3. Configure DuckDB database connection (see SUPERSET_GUIDE.md)"
echo "=========================================="
