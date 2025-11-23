-- Initialize separate schemas for each service in the lakehouse
-- This allows a single PostgreSQL instance to serve multiple services
-- Each service will use its own schema for metadata isolation

-- Create schemas
CREATE SCHEMA IF NOT EXISTS airflow;
CREATE SCHEMA IF NOT EXISTS airbyte;
CREATE SCHEMA IF NOT EXISTS duckdb_catalog;

-- Grant all privileges to postgres user
GRANT ALL PRIVILEGES ON SCHEMA airflow TO postgres;
GRANT ALL PRIVILEGES ON SCHEMA airbyte TO postgres;
GRANT ALL PRIVILEGES ON SCHEMA duckdb_catalog TO postgres;

-- Allow creating objects in each schema
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA airflow TO postgres;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA airflow TO postgres;
GRANT ALL PRIVILEGES ON ALL FUNCTIONS IN SCHEMA airflow TO postgres;

GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA airbyte TO postgres;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA airbyte TO postgres;
GRANT ALL PRIVILEGES ON ALL FUNCTIONS IN SCHEMA airbyte TO postgres;

GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA duckdb_catalog TO postgres;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA duckdb_catalog TO postgres;
GRANT ALL PRIVILEGES ON ALL FUNCTIONS IN SCHEMA duckdb_catalog TO postgres;

-- Set default privileges for future objects
ALTER DEFAULT PRIVILEGES IN SCHEMA airflow GRANT ALL ON TABLES TO postgres;
ALTER DEFAULT PRIVILEGES IN SCHEMA airflow GRANT ALL ON SEQUENCES TO postgres;
ALTER DEFAULT PRIVILEGES IN SCHEMA airflow GRANT ALL ON FUNCTIONS TO postgres;

ALTER DEFAULT PRIVILEGES IN SCHEMA airbyte GRANT ALL ON TABLES TO postgres;
ALTER DEFAULT PRIVILEGES IN SCHEMA airbyte GRANT ALL ON SEQUENCES TO postgres;
ALTER DEFAULT PRIVILEGES IN SCHEMA airbyte GRANT ALL ON FUNCTIONS TO postgres;

ALTER DEFAULT PRIVILEGES IN SCHEMA duckdb_catalog GRANT ALL ON TABLES TO postgres;
ALTER DEFAULT PRIVILEGES IN SCHEMA duckdb_catalog GRANT ALL ON SEQUENCES TO postgres;
ALTER DEFAULT PRIVILEGES IN SCHEMA duckdb_catalog GRANT ALL ON FUNCTIONS TO postgres;

-- Update search path for the database
ALTER DATABASE postgres SET search_path TO public, airflow, airbyte, duckdb_catalog;

-- Log successful initialization
DO $$
BEGIN
    RAISE NOTICE 'Successfully initialized lakehouse schemas: airflow, airbyte, duckdb_catalog';
END $$;
