-- 001_extensions.sql
-- Runs once on first container start. Schema objects arrive via migrations (Phase 4).
CREATE EXTENSION IF NOT EXISTS pgcrypto;   -- gen_random_uuid() for client idempotency keys
CREATE EXTENSION IF NOT EXISTS btree_gist; -- exclusion constraints: no overlapping price periods
CREATE EXTENSION IF NOT EXISTS pg_trgm;    -- fast product name search
