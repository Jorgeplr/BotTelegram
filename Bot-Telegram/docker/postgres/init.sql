-- n8n keeps its own workflows and credentials in a separate database on the
-- same Postgres instance, so the stack needs only one database container.
SELECT 'CREATE DATABASE n8n'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'n8n')\gexec
