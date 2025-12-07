#!/bin/bash
# Build DuckDB Compute Docker image

set -e

IMAGE_NAME="lakehouse/duckdb-compute"
IMAGE_TAG="latest"

echo "=========================================="
echo "Building DuckDB Compute Docker Image"
echo "=========================================="

cd "$(dirname "$0")/../duckdb-compute"

# Detect platform
PLATFORM="linux/amd64"
if [[ $(uname -m) == "arm64" ]]; then
    echo "Detected ARM64 architecture (Apple Silicon)"
    echo "Building for AMD64 to run via Rosetta in Kubernetes"
fi

# Build image
echo "Building Docker image: $IMAGE_NAME:$IMAGE_TAG"
docker build --platform $PLATFORM -t $IMAGE_NAME:$IMAGE_TAG .

echo ""
echo "=========================================="
echo "Build Complete!"
echo "=========================================="
echo "Image: $IMAGE_NAME:$IMAGE_TAG"
echo ""
echo "To push to a registry:"
echo "  docker tag $IMAGE_NAME:$IMAGE_TAG your-registry/$IMAGE_NAME:$IMAGE_TAG"
echo "  docker push your-registry/$IMAGE_NAME:$IMAGE_TAG"
echo ""
echo "To load into local Kubernetes (kind/minikube):"
echo "  kind load docker-image $IMAGE_NAME:$IMAGE_TAG --name lakehouse"
echo "  OR"
echo "  minikube image load $IMAGE_NAME:$IMAGE_TAG"
echo "=========================================="
