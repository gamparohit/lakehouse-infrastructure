#!/bin/bash
# Deploy shared Redis for Lakehouse services
# This Redis instance is used by Apache Superset and Apache Airflow

set -e

NAMESPACE="lakehouse"
RELEASE_NAME="lakehouse-redis"

echo "=========================================="
echo "Deploying Redis for Lakehouse"
echo "=========================================="

# Check if namespace exists
if ! kubectl get namespace $NAMESPACE &> /dev/null; then
    echo "Creating namespace: $NAMESPACE"
    kubectl create namespace $NAMESPACE
fi

# Add Bitnami Helm repository
echo "Adding Bitnami Helm repository..."
helm repo add bitnami https://charts.bitnami.com/bitnami
helm repo update

# Deploy Redis
echo "Deploying Redis..."
cd "$(dirname "$0")/.."

helm upgrade --install $RELEASE_NAME ./redis \
  --namespace $NAMESPACE \
  --create-namespace \
  --wait \
  --timeout 5m

echo ""
echo "=========================================="
echo "Redis Deployment Complete!"
echo "=========================================="

# Get Redis status
echo ""
echo "Redis Status:"
kubectl get pods -n $NAMESPACE -l app.kubernetes.io/name=redis

echo ""
echo "Redis Service:"
kubectl get svc -n $NAMESPACE -l app.kubernetes.io/name=redis

echo ""
echo "=========================================="
echo "Connection Information:"
echo "=========================================="
echo "Host: lakehouse-redis-master.$NAMESPACE.svc.cluster.local"
echo "Port: 6379"
echo "Password: lakehouse-redis"
echo ""
echo "Test connection with:"
echo "kubectl exec -it deployment/$RELEASE_NAME-master -n $NAMESPACE -- redis-cli -a lakehouse-redis ping"
echo "=========================================="
