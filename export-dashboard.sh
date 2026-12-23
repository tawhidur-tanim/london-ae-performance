#!/usr/bin/env bash
# Writes the figures for the web page from the database to docs/data.js.
set -euo pipefail
cd "$(dirname "$0")"
json=$(docker compose exec -T sqlserver bash -c \
    "/opt/mssql-tools18/bin/sqlcmd -C -I -b -m 1 -y 0 -S localhost -U sa -P \"\$MSSQL_SA_PASSWORD\" -d LondonAE -Q 'EXEC report.dashboard_json'")
printf 'const DATA = %s;\n' "$(tr -d '\r\n' <<< "$json")" > docs/data.js
echo "Wrote docs/data.js"
