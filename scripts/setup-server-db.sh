#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# THE PLINTH IQ / Curato Matrix — Server Database Setup Script
#
# Creates the PostgreSQL database (default: plinth_db) and initializes all
# tables, enums, indexes, constraints, PL/pgSQL functions, triggers, and
# required reference data (taxonomy_terms, interaction_permissions, and
# _prisma_migrations) to match the local database schema.
#
# Usage:
#   ./scripts/setup-server-db.sh
#   DB_NAME=plinth_db PGUSER=postgres PGPASSWORD=secret ./scripts/setup-server-db.sh
#   ./scripts/setup-server-db.sh --host localhost --port 5432 --user postgres --db-name plinth_db
#   ./scripts/setup-server-db.sh --seed-admin
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
SQL_FILE="${SCRIPT_DIR}/init-server-db.sql"

PGHOST="${PGHOST:-}"
PGPORT="${PGPORT:-}"
PGUSER="${PGUSER:-}"
PGPASSWORD="${PGPASSWORD:-}"
DB_NAME="${DB_NAME:-}"
MAINTENANCE_DB="${MAINTENANCE_DB:-postgres}"
SEED_ADMIN=false
FORCE_RECREATE=false

print_usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Options:
  --host HOST              PostgreSQL host (default: from DATABASE_URL or localhost)
  --port PORT              PostgreSQL port (default: from DATABASE_URL or 5432)
  --user USER              PostgreSQL user (default: from DATABASE_URL or postgres)
  --password PASS          PostgreSQL password (or set PGPASSWORD env var)
  --db-name NAME           Target database name (default: from DATABASE_URL or plinth_db)
  --maintenance-db NAME    Maintenance DB for CREATE DATABASE (default: postgres)
  --seed-admin             Run 'npm run prisma:seed' after creating tables
  --force-recreate         DROP and recreate the target database if it already exists
  -h, --help               Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --host) PGHOST="$2"; shift 2 ;;
    --port) PGPORT="$2"; shift 2 ;;
    --user) PGUSER="$2"; shift 2 ;;
    --password) PGPASSWORD="$2"; shift 2 ;;
    --db-name) DB_NAME="$2"; shift 2 ;;
    --maintenance-db) MAINTENANCE_DB="$2"; shift 2 ;;
    --seed-admin) SEED_ADMIN=true; shift ;;
    --force-recreate) FORCE_RECREATE=true; shift ;;
    -h|--help) print_usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; print_usage; exit 1 ;;
  esac
done

# Load DATABASE_URL from .env if not already provided via environment/flags
if [[ -z "${DATABASE_URL:-}" && -f "${PROJECT_ROOT}/.env" ]]; then
  ENV_DB_URL="$(grep -E '^DATABASE_URL=' "${PROJECT_ROOT}/.env" | head -n 1 | cut -d '=' -f2- | sed -e 's/^"//' -e 's/"$//' -e "s/^'//" -e "s/'$//" || true)"
  if [[ -n "${ENV_DB_URL}" ]]; then
    DATABASE_URL="${ENV_DB_URL}"
  fi
fi

# Parse postgresql://USER:PASSWORD@HOST:PORT/DB_NAME if DATABASE_URL is set
if [[ -n "${DATABASE_URL:-}" ]]; then
  stripped="${DATABASE_URL#postgresql://}"
  stripped="${stripped#postgres://}"
  stripped="${stripped%%\?*}"

  if [[ "${stripped}" == *"@"* ]]; then
    creds="${stripped%%@*}"
    host_db="${stripped#*@}"
    url_user="${creds%%:*}"
    url_pass=""
    if [[ "${creds}" == *":"* ]]; then
      url_pass="${creds#*:}"
    fi
  else
    host_db="${stripped}"
    url_user=""
    url_pass=""
  fi

  host_port="${host_db%%/*}"
  url_db="${host_db#*/}"
  url_host="${host_port%%:*}"
  url_port=""
  if [[ "${host_port}" == *":"* ]]; then
    url_port="${host_port#*:}"
  fi

  PGUSER="${PGUSER:-${url_user}}"
  PGPASSWORD="${PGPASSWORD:-${url_pass}}"
  PGHOST="${PGHOST:-${url_host}}"
  PGPORT="${PGPORT:-${url_port}}"
  DB_NAME="${DB_NAME:-${url_db}}"
fi

PGHOST="${PGHOST:-localhost}"
PGPORT="${PGPORT:-5432}"
PGUSER="${PGUSER:-postgres}"
DB_NAME="${DB_NAME:-plinth_db}"

if ! command -v psql >/dev/null 2>&1; then
  echo "Error: 'psql' is not installed or not in PATH. Install postgresql-client first." >&2
  exit 1
fi

if [[ ! -f "${SQL_FILE}" ]]; then
  echo "Error: SQL file not found at ${SQL_FILE}" >&2
  exit 1
fi

if [[ ! "${DB_NAME}" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]; then
  echo "Error: Invalid database name '${DB_NAME}'. Use letters, digits, and underscores only." >&2
  exit 1
fi

export PGHOST PGPORT PGUSER PGPASSWORD

PSQL_BASE=(psql -h "${PGHOST}" -p "${PGPORT}" -U "${PGUSER}" -v ON_ERROR_STOP=1)

echo "==> Checking connection to PostgreSQL at ${PGHOST}:${PGPORT} as ${PGUSER}..."
"${PSQL_BASE[@]}" -d "${MAINTENANCE_DB}" -tAc "SELECT 1;" >/dev/null

DB_EXISTS="$("${PSQL_BASE[@]}" -d "${MAINTENANCE_DB}" -tAc "SELECT 1 FROM pg_database WHERE datname = '${DB_NAME}';")"

if [[ "${DB_EXISTS}" == "1" ]]; then
  if [[ "${FORCE_RECREATE}" == "true" ]]; then
    echo "==> Dropping existing database '${DB_NAME}' (--force-recreate)..."
    "${PSQL_BASE[@]}" -d "${MAINTENANCE_DB}" -c "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname = '${DB_NAME}' AND pid <> pg_backend_pid();" >/dev/null
    "${PSQL_BASE[@]}" -d "${MAINTENANCE_DB}" -c "DROP DATABASE \"${DB_NAME}\";"
    DB_EXISTS=""
  else
    EXISTING_TABLES="$("${PSQL_BASE[@]}" -d "${DB_NAME}" -tAc "SELECT COUNT(*) FROM pg_tables WHERE schemaname = 'public';")"
    if [[ "${EXISTING_TABLES}" -gt 0 ]]; then
      echo "Error: Database '${DB_NAME}' already exists and contains ${EXISTING_TABLES} table(s) in schema 'public'." >&2
      echo "Refusing to modify an existing non-empty database. Use a fresh --db-name or pass --force-recreate." >&2
      exit 1
    fi
    echo "==> Database '${DB_NAME}' exists and is empty."
  fi
fi

if [[ "${DB_EXISTS}" != "1" ]]; then
  echo "==> Creating database '${DB_NAME}'..."
  "${PSQL_BASE[@]}" -d "${MAINTENANCE_DB}" -c "CREATE DATABASE \"${DB_NAME}\" ENCODING 'UTF8';"
fi

echo "==> Applying schema, functions, triggers, and reference data from ${SQL_FILE}..."
"${PSQL_BASE[@]}" -d "${DB_NAME}" -f "${SQL_FILE}" >/dev/null

TABLE_COUNT="$("${PSQL_BASE[@]}" -d "${DB_NAME}" -tAc "SELECT COUNT(*) FROM pg_tables WHERE schemaname = 'public';")"
TRIGGER_COUNT="$("${PSQL_BASE[@]}" -d "${DB_NAME}" -tAc "SELECT COUNT(*) FROM pg_trigger t JOIN pg_class c ON t.tgrelid = c.oid JOIN pg_namespace n ON c.relnamespace = n.oid WHERE n.nspname = 'public' AND NOT t.tgisinternal;")"
FUNCTION_COUNT="$("${PSQL_BASE[@]}" -d "${DB_NAME}" -tAc "SELECT COUNT(*) FROM pg_proc p JOIN pg_namespace n ON p.pronamespace = n.oid WHERE n.nspname = 'public';")"
TAXONOMY_COUNT="$("${PSQL_BASE[@]}" -d "${DB_NAME}" -tAc "SELECT COUNT(*) FROM public.taxonomy_terms;")"
PERMISSION_COUNT="$("${PSQL_BASE[@]}" -d "${DB_NAME}" -tAc "SELECT COUNT(*) FROM public.interaction_permissions;")"
MIGRATION_COUNT="$("${PSQL_BASE[@]}" -d "${DB_NAME}" -tAc "SELECT COUNT(*) FROM public._prisma_migrations;")"

echo "==> Database '${DB_NAME}' initialized successfully!"
echo "    Tables:                  ${TABLE_COUNT}"
echo "    Functions:               ${FUNCTION_COUNT}"
echo "    Triggers:                ${TRIGGER_COUNT}"
echo "    taxonomy_terms rows:     ${TAXONOMY_COUNT}"
echo "    interaction_permissions: ${PERMISSION_COUNT}"
echo "    _prisma_migrations rows: ${MIGRATION_COUNT}"

if [[ "${SEED_ADMIN}" == "true" ]]; then
  if command -v npm >/dev/null 2>&1; then
    echo "==> Seeding admin user via 'npm run prisma:seed'..."
    (cd "${PROJECT_ROOT}" && npm run prisma:seed)
  else
    echo "Warning: 'npm' not found; skipping admin seed." >&2
  fi
fi
