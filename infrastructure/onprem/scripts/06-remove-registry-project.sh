#!/usr/bin/env bash
set -euo pipefail
APP="${1:?Usage: 06-remove-registry-project.sh <project-name> <registry-url> <admin-user>}"
CONTAINER_REGISTRY_URL="${2:?Provide registry URL, e.g. https://ocr.spacetimewave.com}"
ADMIN_USER="${3:?Provide registry administrator username}"
[[ "$APP" =~ ^[a-z0-9]([-a-z0-9]*[a-z0-9])?$ ]] || { echo "Invalid project name" >&2; exit 1; }
for tool in curl jq; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "Missing required tool: $tool" >&2
    exit 1
  fi
done
read -r -s -p "Registry administrator password: " ADMIN_PASSWORD; echo
AUTH="${ADMIN_USER}:${ADMIN_PASSWORD}"
API="${CONTAINER_REGISTRY_URL%/}/api/v2.0"
PROJECT_ID="$(curl -fsS -u "$AUTH" "$API/projects?q=name%3D$APP&page=1&page_size=100" | jq -r --arg name "$APP" '.[] | select(.name == $name) | .project_id' | head -n 1)"
if [[ -z "$PROJECT_ID" ]]; then
  echo "Registry project '$APP' does not exist." >&2
  exit 1
fi
echo "This permanently deletes registry project '$APP' (including all its images)."
read -r -p "Type the project name to confirm deletion: " CONFIRM
if [[ "$CONFIRM" != "$APP" ]]; then
  echo "Confirmation did not match; nothing was deleted." >&2
  exit 1
fi
curl -fsS -u "$AUTH" -X DELETE "$API/projects/$PROJECT_ID"
echo "Removed registry project '$APP'."
