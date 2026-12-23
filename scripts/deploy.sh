#!/usr/bin/env bash
# git pull + Docker neu bauen/starten (auf dem App-Host)

set -euo pipefail

REPO_DIR="/opt/learnai"
cd "$REPO_DIR"

if [[ ! -f .env ]]; then
  echo "FEHLER: .env fehlt. Einmalig: bash scripts/init_db.sh" >&2
  exit 1
fi

if [[ -d .git ]]; then
  echo "==> git pull"
  git pull
else
  echo "WARNUNG: kein git-Repo — manueller Stand, kein pull" >&2
fi

echo "==> Build & start"
docker compose build
docker compose up -d

set -a
# shellcheck disable=SC1091
source .env
set +a
_publish="${PUBLISH_BIND:-127.0.0.1}"
_api_port="${API_PORT:-8000}"
# Prod bindet oft nur PUBLISH_BIND (LAN-IP), nicht 127.0.0.1 — siehe .env.example HEALTH_URL
HEALTH_URL="${HEALTH_URL:-http://${_publish}:${_api_port}/api/v1/health}"
echo "==> Health: ${HEALTH_URL}"
health_ok=0
for _ in $(seq 1 15); do
  if curl -fsS "${HEALTH_URL}" >/dev/null; then
    health_ok=1
    curl -fsS "${HEALTH_URL}"
    break
  fi
  sleep 2
done
if [[ "${health_ok}" -ne 1 ]]; then
  echo ""
  echo "==> Container-Logs:"
  docker compose logs --tail 30
  exit 1
fi
echo ""

echo "==> Fertig."
