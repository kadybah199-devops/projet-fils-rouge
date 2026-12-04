#!/usr/bin/env bash
set -euo pipefail

# Crée ou met à jour le job Jenkins "ic-webapp-pipeline".
# Utilisation:
#   ./jenkins/seed_job.sh http://IP_JENKINS:8080 admin API_TOKEN

JENKINS_URL="${1:-${JENKINS_URL:-}}"
JENKINS_USER="${2:-${JENKINS_USER:-}}"
JENKINS_TOKEN="${3:-${JENKINS_TOKEN:-}}"
JOB_NAME="${JOB_NAME:-ic-webapp-pipeline}"
REPOSITORY_URL="${REPOSITORY_URL:-https://github.com/kadybah199-devops/projet-fils-rouge.git}"

if [[ -z "$JENKINS_URL" || -z "$JENKINS_USER" || -z "$JENKINS_TOKEN" ]]; then
  echo "Usage: $0 <jenkins-url> <username> <api-token>" >&2
  echo "Vous pouvez aussi utiliser JENKINS_URL, JENKINS_USER et JENKINS_TOKEN." >&2
  exit 1
fi

for command in curl python3; do
  if ! command -v "$command" >/dev/null 2>&1; then
    echo "Commande requise introuvable: $command" >&2
    exit 1
  fi
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE="${SCRIPT_DIR}/jobs/${JOB_NAME}.xml"
if [[ ! -f "$TEMPLATE" ]]; then
  echo "Fichier XML du job introuvable: $TEMPLATE" >&2
  exit 1
fi

JENKINS_URL="${JENKINS_URL%/}"
AUTH=(-u "${JENKINS_USER}:${JENKINS_TOKEN}")
HEADERS=(--header 'Content-Type: application/xml')

# Vérifie que Jenkins est joignable avec les identifiants fournis.
if ! curl -fsS "${AUTH[@]}" "${JENKINS_URL}/api/json" >/dev/null; then
  echo "Impossible de contacter Jenkins ou identifiants invalides: ${JENKINS_URL}" >&2
  exit 1
fi

CRUMB_FIELD=""
CRUMB_VALUE=""
if CRUMB_JSON="$(curl -fsS "${AUTH[@]}" "${JENKINS_URL}/crumbIssuer/api/json" 2>/dev/null)"; then
  read -r CRUMB_FIELD CRUMB_VALUE <<<"$(python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["crumbRequestField"], d["crumb"])' <<<"$CRUMB_JSON")"
  HEADERS+=(--header "${CRUMB_FIELD}: ${CRUMB_VALUE}")
fi

# Jenkins impose UTF-8 pour les configurations XML.
JOB_XML="$(mktemp)"
python3 - "$TEMPLATE" "$REPOSITORY_URL" >"$JOB_XML" <<'PY'
import sys

path, repository = sys.argv[1], sys.argv[2]
xml = open(path, "r", encoding="utf-8").read()
old_url = "https://github.com/kadybah199-devops/projet-fils-rouge.git"
xml = xml.replace(old_url, repository)
print(xml, end="")
PY

HTTP_CODE="$(curl -sS "${AUTH[@]}" -o /dev/null -w '%{http_code}' "${JENKINS_URL}/job/${JOB_NAME}/api/json" || true)"

if [[ "$HTTP_CODE" == "200" ]]; then
  echo "Le job existe déjà. Mise à jour de ${JOB_NAME}..."
  curl -fsS "${AUTH[@]}" "${HEADERS[@]}" --data-binary "@${JOB_XML}" \
    "${JENKINS_URL}/job/${JOB_NAME}/config.xml"
else
  echo "Création du job ${JOB_NAME}..."
  curl -fsS "${AUTH[@]}" "${HEADERS[@]}" --data-binary "@${JOB_XML}" \
    "${JENKINS_URL}/createItem?name=${JOB_NAME}"
fi

rm -f "$JOB_XML"

echo "Job Jenkins créé/mis à jour: ${JENKINS_URL}/job/${JOB_NAME}/"
