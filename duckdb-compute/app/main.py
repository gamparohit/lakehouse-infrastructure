"""
DuckDB Compute Service - REST API for executing DuckDB queries
Supports both in-process execution and Kubernetes Job-based execution
"""

from fastapi import FastAPI, HTTPException, BackgroundTasks
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field
from typing import Optional, Dict, Any, List
import duckdb
import os
import logging
from datetime import datetime
import hashlib

# Kubernetes client (optional, for job-based execution)
try:
    from kubernetes import client, config
    try:
        config.load_incluster_config()
        K8S_AVAILABLE = True
    except:
        K8S_AVAILABLE = False
        logging.warning("Running outside Kubernetes cluster, job-based execution disabled")
except ImportError:
    K8S_AVAILABLE = False
    logging.warning("Kubernetes client not available, job-based execution disabled")

# Logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

# FastAPI app
app = FastAPI(
    title="DuckDB Compute Service",
    description="REST API for executing DuckDB queries against MinIO data lake",
    version="1.0.0"
)

# Configuration from environment
MINIO_ENDPOINT = os.getenv("MINIO_ENDPOINT", "lakehouse-minio:9000")
MINIO_ACCESS_KEY = os.getenv("MINIO_ACCESS_KEY", "lakehouse")
MINIO_SECRET_KEY = os.getenv("MINIO_SECRET_KEY", "lakehouse123")
MINIO_USE_SSL = os.getenv("MINIO_USE_SSL", "false").lower() == "true"
NAMESPACE = os.getenv("KUBERNETES_NAMESPACE", "lakehouse")

# Request/Response Models
class QueryRequest(BaseModel):
    sql: str = Field(..., description="SQL query to execute")
    mode: str = Field("sync", description="Execution mode: 'sync' for immediate, 'async' for Kubernetes Job")
    timeout: int = Field(300, description="Query timeout in seconds")
    max_rows: int = Field(10000, description="Maximum number of rows to return")

class QueryResponse(BaseModel):
    status: str
    columns: Optional[List[str]] = None
    data: Optional[List[List[Any]]] = None
    row_count: Optional[int] = None
    execution_time: Optional[float] = None
    job_id: Optional[str] = None
    error: Optional[str] = None

class HealthResponse(BaseModel):
    status: str
    version: str
    duckdb_version: str
    minio_configured: bool
    k8s_available: bool


def get_duckdb_connection():
    """Create a DuckDB connection with MinIO configuration"""
    con = duckdb.connect(':memory:')
    
    # Configure S3/MinIO
    con.execute("INSTALL httpfs;")
    con.execute("LOAD httpfs;")
    con.execute(f"SET s3_endpoint='{MINIO_ENDPOINT}';")
    con.execute(f"SET s3_access_key_id='{MINIO_ACCESS_KEY}';")
    con.execute(f"SET s3_secret_access_key='{MINIO_SECRET_KEY}';")
    con.execute(f"SET s3_use_ssl={str(MINIO_USE_SSL).lower()};")
    
    logger.info("DuckDB connection configured with MinIO settings")
    return con


@app.get("/health", response_model=HealthResponse)
async def health_check():
    """Health check endpoint"""
    return HealthResponse(
        status="healthy",
        version="1.0.0",
        duckdb_version=duckdb.__version__,
        minio_configured=bool(MINIO_ENDPOINT),
        k8s_available=K8S_AVAILABLE
    )


@app.post("/query", response_model=QueryResponse)
async def execute_query(request: QueryRequest, background_tasks: BackgroundTasks):
    """
    Execute a DuckDB query
    
    Supports two modes:
    - sync: Execute immediately in-process (default, for quick queries)
    - async: Create a Kubernetes Job for heavy queries (requires K8s)
    """
    
    if request.mode == "async" and not K8S_AVAILABLE:
        raise HTTPException(
            status_code=503,
            detail="Async mode not available: Kubernetes client not configured"
        )
    
    if request.mode == "async":
        # Create Kubernetes Job for heavy query
        job_id = create_query_job(request.sql, request.timeout, request.max_rows)
        return QueryResponse(
            status="submitted",
            job_id=job_id
        )
    
    else:
        # Execute query synchronously
        try:
            start_time = datetime.now()
            
            # Create connection
            con = get_duckdb_connection()
            
            # Execute query
            result = con.execute(request.sql).fetchall()
            columns = [desc[0] for desc in con.description] if con.description else []
            
            # Limit rows
            if len(result) > request.max_rows:
                logger.warning(f"Query returned {len(result)} rows, limiting to {request.max_rows}")
                result = result[:request.max_rows]
            
            execution_time = (datetime.now() - start_time).total_seconds()
            
            # Close connection
            con.close()
            
            logger.info(f"Query executed successfully: {len(result)} rows in {execution_time:.2f}s")
            
            return QueryResponse(
                status="success",
                columns=columns,
                data=result,
                row_count=len(result),
                execution_time=execution_time
            )
            
        except Exception as e:
            logger.error(f"Query execution failed: {str(e)}")
            raise HTTPException(status_code=400, detail=f"Query execution failed: {str(e)}")


@app.get("/job/{job_id}")
async def get_job_status(job_id: str):
    """Get status of an async query job"""
    if not K8S_AVAILABLE:
        raise HTTPException(status_code=503, detail="Job management not available")
    
    try:
        batch_v1 = client.BatchV1Api()
        job = batch_v1.read_namespaced_job(name=job_id, namespace=NAMESPACE)
        
        # Get job status
        if job.status.succeeded:
            status = "completed"
        elif job.status.failed:
            status = "failed"
        elif job.status.active:
            status = "running"
        else:
            status = "pending"
        
        return {
            "job_id": job_id,
            "status": status,
            "start_time": job.status.start_time,
            "completion_time": job.status.completion_time
        }
        
    except client.exceptions.ApiException as e:
        if e.status == 404:
            raise HTTPException(status_code=404, detail=f"Job {job_id} not found")
        raise HTTPException(status_code=500, detail=str(e))


def create_query_job(sql: str, timeout: int, max_rows: int) -> str:
    """Create a Kubernetes Job for query execution"""
    
    # Generate job ID
    job_id = f"duckdb-query-{hashlib.md5(sql.encode()).hexdigest()[:8]}-{int(datetime.now().timestamp())}"
    
    # Job spec
    batch_v1 = client.BatchV1Api()
    
    job = client.V1Job(
        api_version="batch/v1",
        kind="Job",
        metadata=client.V1ObjectMeta(
            name=job_id,
            namespace=NAMESPACE,
            labels={
                "app": "duckdb-compute",
                "type": "query-job"
            }
        ),
        spec=client.V1JobSpec(
            ttl_seconds_after_finished=3600,  # Clean up after 1 hour
            backoff_limit=1,
            template=client.V1PodTemplateSpec(
                metadata=client.V1ObjectMeta(
                    labels={
                        "app": "duckdb-compute",
                        "job-id": job_id
                    }
                ),
                spec=client.V1PodSpec(
                    restart_policy="Never",
                    containers=[
                        client.V1Container(
                            name="query-executor",
                            image="lakehouse/duckdb-compute:latest",
                            command=["python"],
                            args=["-c", f"import duckdb; con = duckdb.connect(':memory:'); con.execute(\"{sql}\").show()"],
                            env=[
                                client.V1EnvVar(name="MINIO_ENDPOINT", value=MINIO_ENDPOINT),
                                client.V1EnvVar(name="MINIO_ACCESS_KEY", value=MINIO_ACCESS_KEY),
                                client.V1EnvVar(name="MINIO_SECRET_KEY", value=MINIO_SECRET_KEY),
                            ],
                            resources=client.V1ResourceRequirements(
                                requests={"memory": "1Gi", "cpu": "500m"},
                                limits={"memory": "2Gi", "cpu": "1000m"}
                            )
                        )
                    ]
                )
            )
        )
    )
    
    # Create job
    batch_v1.create_namespaced_job(namespace=NAMESPACE, body=job)
    logger.info(f"Created query job: {job_id}")
    
    return job_id


@app.get("/")
async def root():
    """Root endpoint"""
    return {
        "service": "DuckDB Compute Service",
        "version": "1.0.0",
        "endpoints": {
            "health": "/health",
            "query": "/query (POST)",
            "job_status": "/job/{job_id} (GET)"
        }
    }


if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)
