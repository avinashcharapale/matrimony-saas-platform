-- Runs only on first Postgres init (empty data volume).
-- Creates an application role used by services. Services manage per-service schemas.
-- Keep credentials in .env (POSTGRES_APP_USER/POSTGRES_APP_PASSWORD).

\set app_user `echo "$POSTGRES_APP_USER"`
\set app_pass `echo "$POSTGRES_APP_PASSWORD"`

DO $$
BEGIN
  IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = :'app_user') THEN
    EXECUTE format('CREATE ROLE %I LOGIN PASSWORD %L', :'app_user', :'app_pass');
  END IF;
END
$$;

GRANT CONNECT ON DATABASE :"POSTGRES_DB" TO :"app_user";
GRANT USAGE, CREATE ON SCHEMA public TO :"app_user";

-- Ensure future objects in public are usable; per-service schemas are created by EF/DataMigrator.
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO :"app_user";
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT USAGE, SELECT, UPDATE ON SEQUENCES TO :"app_user";
