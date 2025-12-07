#!/bin/bash
# Deploy lakehouse infrastructure for LOCAL development
# Optimized for 16GB RAM systems - no resource limits
# Run this script from the lakehouse-infrastructure directory

set -e

echo "========================================="
echo "Lakehouse LOCAL Infrastructure Deployment"
echo "Optimized for 16GB RAM"
echo "========================================="

# Configuration
NAMESPACE="lakehouse"
HELM_TIMEOUT="10m"

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${YELLOW}NOTE: This deployment uses values-local.yaml files with NO resource limits${NC}"
echo -e "${YELLOW}      to work on systems with 16GB RAM${NC}"
echo ""

# Create namespace
echo -e "${BLUE}Creating namespace: $NAMESPACE${NC}"
kubectl create namespace $NAMESPACE --dry-run=client -o yaml | kubectl apply -f -

# Add Helm repositories
echo -e "${BLUE}Adding Helm repositories${NC}"
helm repo add bitnami https://charts.bitnami.com/bitnami
helm repo add minio https://charts.min.io/
helm repo add apache-airflow https://airflow.apache.org
helm repo update

# Deploy PostgreSQL
echo -e "${GREEN}1. Deploying PostgreSQL (local mode - no resource limits)...${NC}"
cd postgres
helm dependency update
helm upgrade --install lakehouse-postgres . \
  --namespace $NAMESPACE \
  --timeout $HELM_TIMEOUT \
  -f values.yaml \
  -f values-local.yaml \
  --wait
cd ..

echo -e "${GREEN}Waiting for PostgreSQL to be ready...${NC}"
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=postgresql -n $NAMESPACE --timeout=300s

# Deploy MinIO
echo -e "${GREEN}2. Deploying MinIO (local mode - no resource limits)...${NC}"
cd minio
helm dependency update
helm upgrade --install lakehouse-minio . \
  --namespace $NAMESPACE \
  --timeout $HELM_TIMEOUT \
  -f values.yaml \
  -f values-local.yaml \
  --wait
cd ..

echo -e "${GREEN}Waiting for MinIO to be ready...${NC}"
kubectl wait --for=condition=ready pod -l app=minio -n $NAMESPACE --timeout=300s

# Deploy Redis
echo -e "${GREEN}3. Deploying Redis (local mode - no resource limits)...${NC}"
cd redis
helm dependency update
helm upgrade --install lakehouse-redis . \
  --namespace $NAMESPACE \
  --timeout $HELM_TIMEOUT \
  -f values.yaml \
  -f values-local.yaml \
  --wait
cd ..

echo -e "${GREEN}Waiting for Redis to be ready...${NC}"
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=redis -n $NAMESPACE --timeout=300s

# Deploy Airflow
echo -e "${GREEN}4. Deploying Airflow (local mode - no resource limits)...${NC}"
cd airflow
helm dependency update
helm upgrade --install lakehouse-airflow . \
  --namespace $NAMESPACE \
  --timeout $HELM_TIMEOUT \
  -f values.yaml \
  -f values-local.yaml \
  --wait
cd ..

echo -e "${GREEN}Waiting for Airflow to be ready...${NC}"
kubectl wait --for=condition=ready pod -l component=webserver -n $NAMESPACE --timeout=300s

# Deploy DuckDB Compute Service
echo -e "${GREEN}5. Deploying DuckDB Compute Service...${NC}"
kubectl apply -f duckdb-compute/deployment.yaml
echo -e "${GREEN}Waiting for DuckDB Compute to be ready...${NC}"
kubectl wait --for=condition=ready pod -l app=duckdb-compute -n $NAMESPACE --timeout=300s

# Deploy Superset
echo -e "${GREEN}6. Deploying Apache Superset (local mode - minimal replicas)...${NC}"
cd superset
helm dependency update
helm upgrade --install lakehouse-superset . \
  --namespace $NAMESPACE \
  --timeout $HELM_TIMEOUT \
  -f values.yaml \
  -f values-local.yaml \
  --wait
cd ..

echo -e "${GREEN}Waiting for Superset to be ready...${NC}"
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=superset -n $NAMESPACE --timeout=600s


echo ""
echo -e "${GREEN}========================================="
echo "LOCAL Deployment Complete!"
echo "=========================================${NC}"
echo ""
echo -e "${YELLOW}Resource Usage Note:${NC}"
echo "  All components deployed WITHOUT resource limits"
echo "  Optimized for 16GB RAM systems"
echo ""
echo "Access the services:"
echo ""
echo "Superset BI:"
echo "  kubectl port-forward svc/lakehouse-superset 8088:8088 -n $NAMESPACE"
echo "  URL: http://localhost:8088"
echo "  Username: admin"
echo "  Password: admin"
echo ""
echo "DuckDB Compute API:"
echo "  kubectl port-forward svc/duckdb-compute 8000:8000 -n $NAMESPACE"
echo "  URL: http://localhost:8000"
echo "  Health: http://localhost:8000/health"
echo ""
echo "Airflow UI:"
echo "  kubectl port-forward svc/lakehouse-airflow-webserver 8080:8080 -n $NAMESPACE"
echo "  URL: http://localhost:8080"
echo "  Username: admin"
echo "  Password: \$(kubectl get secret lakehouse-airflow-webserver-secret -n $NAMESPACE -o jsonpath='{.data.admin-password}' | base64 -d)"
echo ""
echo "MinIO Console:"
echo "  kubectl port-forward svc/lakehouse-minio-console 9001:9001 -n $NAMESPACE"
echo "  URL: http://localhost:9001"
echo "  Username: minioadmin"
echo "  Password: minioadmin123"
echo ""
echo "To check all pods:"
echo "  kubectl get pods -n $NAMESPACE"
echo ""
echo "To check resource usage:"
echo "  kubectl top pods -n $NAMESPACE"
echo "  kubectl top nodes"
echo ""
