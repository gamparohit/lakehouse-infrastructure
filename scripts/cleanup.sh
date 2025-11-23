#!/bin/bash
# Cleanup all lakehouse infrastructure components from Kubernetes
# Run this script from the lakehouse-infrastructure directory

set -e

echo "=================================="
echo "Lakehouse Infrastructure Cleanup"
echo "=================================="

# Configuration
NAMESPACE="lakehouse"

# Colors for output
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${YELLOW}WARNING: This will delete all lakehouse infrastructure!${NC}"
echo -e "${YELLOW}Press Ctrl+C to cancel, or wait 5 seconds to continue...${NC}"
sleep 5

# Uninstall Helm releases
echo -e "${RED}Uninstalling Airflow...${NC}"
helm uninstall lakehouse-airflow -n $NAMESPACE || true

echo -e "${RED}Uninstalling Airbyte...${NC}"
helm uninstall lakehouse-airbyte -n $NAMESPACE || true

echo -e "${RED}Uninstalling MinIO...${NC}"
helm uninstall lakehouse-minio -n $NAMESPACE || true

echo -e "${RED}Uninstalling PostgreSQL...${NC}"
helm uninstall lakehouse-postgres -n $NAMESPACE || true

# Wait for resources to be deleted
echo "Waiting for pods to terminate..."
sleep 10

# Delete PVCs (optional - uncomment if you want to delete data)
# echo -e "${RED}Deleting PVCs...${NC}"
# kubectl delete pvc --all -n $NAMESPACE

# Delete namespace
echo -e "${RED}Deleting namespace: $NAMESPACE${NC}"
kubectl delete namespace $NAMESPACE || true

echo ""
echo "Cleanup complete!"
echo ""
