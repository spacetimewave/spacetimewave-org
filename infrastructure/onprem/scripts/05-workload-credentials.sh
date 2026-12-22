#!/usr/bin/env bash
set -euo pipefail
ACTION="${1:?Usage: 05-workload-credentials.sh create|rotate|revoke <workload> <registry-url> <admin-user>}"
APP="${2:?Provide a workload name (DNS label)}"
CONTAINER_REGISTRY_URL="${3:?Provide registry URL, e.g. https://ocr.spacetimewave.com}"
ADMIN_USER="${4:?Provide Harbor administrator username}"
[[ "$APP" =~ ^[a-z0-9]([-a-z0-9]*[a-z0-9])?$ ]] || { echo "Invalid workload name" >&2; exit 1; }
for tool in curl jq kubectl; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "Missing required tool: $tool" >&2
    if [[ "$tool" == jq ]]; then
      echo "Install it in Ubuntu with: sudo apt-get update && sudo apt-get install -y jq" >&2
    fi
    exit 1
  fi
done
read -r -s -p "Harbor administrator password: " ADMIN_PASSWORD; echo
AUTH="${ADMIN_USER}:${ADMIN_PASSWORD}"
API="${CONTAINER_REGISTRY_URL%/}/api/v2.0"
if PROJECT_JSON="$(curl -sS --fail-with-body -u "$AUTH" -H 'X-Is-Resource-Name: true' "$API/projects/$APP" 2>/dev/null)"; then
  PROJECT_ID="$(jq -r '.project_id // empty' <<<"$PROJECT_JSON")"
else
  PROJECT_ID=""
fi
if [[ -z "$PROJECT_ID" && "$ACTION" != revoke ]]; then
  curl -sS --fail-with-body -u "$AUTH" -H 'Content-Type: application/json' -X POST "$API/projects" \
    -d "{\"project_name\":\"$APP\",\"metadata\":{\"public\":\"false\"}}"
  PROJECT_JSON="$(curl -sS --fail-with-body -u "$AUTH" -H 'X-Is-Resource-Name: true' "$API/projects/$APP")"
  PROJECT_ID="$(jq -r '.project_id // empty' <<<"$PROJECT_JSON")"
fi
[[ -n "$PROJECT_ID" ]] || { echo "Could not resolve registry project '$APP'" >&2; exit 1; }
ROBOT_NAME="${APP}-deploy"
[[ "$ACTION" == create || "$ACTION" == rotate || "$ACTION" == revoke ]] || { echo "Action must be create, rotate, or revoke" >&2; exit 1; }
list_project_robots() {
  curl -sS --fail-with-body -u "$AUTH" \
    "$API/robots?q=Level%3Dproject%2CProjectID%3D${PROJECT_ID}&page=1&page_size=100"
}
find_robot_id() {
  list_project_robots | jq -r --arg suffix "+${ROBOT_NAME}" \
    '[.[] | select(.name | endswith($suffix))][0].id // empty'
}
case "$ACTION" in
  create|rotate)
    # A Harbor robot secret is shown only once. Replace any old account so
    # this command always returns credentials that can be saved and used.
    ROBOT_ID="$(find_robot_id)"
    if [[ -n "$ROBOT_ID" ]]; then
      curl -sS --fail-with-body -u "$AUTH" -X DELETE "$API/robots/$ROBOT_ID" >/dev/null
    fi
    if [[ "$ACTION" == rotate ]]; then
      # TokenRequest tokens are not revoked individually. Deleting the
      # ServiceAccount invalidates its previously issued tokens by UID.
      kubectl -n "$APP" delete serviceaccount github-deployer --ignore-not-found
    fi
    ROBOT="$(curl -sS --fail-with-body -u "$AUTH" -H 'Content-Type: application/json' -X POST "$API/robots" \
      -d "{\"name\":\"$ROBOT_NAME\",\"description\":\"CI for $APP\",\"duration\":90,\"level\":\"project\",\"permissions\":[{\"kind\":\"project\",\"namespace\":\"$APP\",\"access\":[{\"resource\":\"repository\",\"action\":\"pull\"},{\"resource\":\"repository\",\"action\":\"push\"}]}]}")"
    ROBOT_ID="$(jq -r '.id // empty' <<<"$ROBOT")"
    ROBOT_USERNAME="$(jq -r '.name // empty' <<<"$ROBOT")"
    # Harbor's API has returned both short and full names across versions.
    # Docker needs the full project robot username.
    case "$ROBOT_USERNAME" in
      robot\$*) ;;
      *) ROBOT_USERNAME="robot\$${APP}+${ROBOT_NAME}" ;;
    esac
    ROBOT_SECRET="$(jq -r '.secret // empty' <<<"$ROBOT")"
    [[ -n "$ROBOT_ID" && -n "$ROBOT_USERNAME" && -n "$ROBOT_SECRET" ]] || {
      echo "Harbor did not return a complete robot account; refusing to print credentials." >&2
      exit 1
    }
    ROBOT_RECORD="$(curl -sS --fail-with-body -u "$AUTH" "$API/robots/$ROBOT_ID")"
    jq -e --argjson project_id "$PROJECT_ID" --arg namespace "$APP" \
      '(.level == "project") and ((.permissions // []) | any(.kind == "project" and .namespace == $namespace and ([.access[]? | select(.resource == "repository" and .action == "pull")] | length > 0) and ([.access[]? | select(.resource == "repository" and .action == "push")] | length > 0)))' \
      <<<"$ROBOT_RECORD" >/dev/null || {
      echo "Harbor created robot $ROBOT_ID, but its project pull/push permissions could not be verified." >&2
      exit 1
    }
    LISTED_ROBOT_ID="$(find_robot_id)"
    [[ "$LISTED_ROBOT_ID" == "$ROBOT_ID" ]] || {
      echo "Harbor created robot $ROBOT_ID but it is not visible in the project robot list; refusing to print credentials." >&2
      exit 1
    }
    printf 'Harbor robot username: %s\nHarbor robot secret: %s\n' "$ROBOT_USERNAME" "$ROBOT_SECRET"
    bash "$(dirname -- "${BASH_SOURCE[0]}")/04-provision-app-namespace.sh" "$APP"
    echo "Kubernetes deployment token (request is for 720h; server may adjust lifetime):"
    kubectl -n "$APP" create token github-deployer --duration=720h
    ;;
  revoke)
    [[ -n "$PROJECT_ID" ]] || { echo "Harbor project $APP does not exist" >&2; exit 1; }
    ROBOT_ID="$(curl -sS --fail-with-body -u "$AUTH" "$API/robots?q=Level%3Dproject%2CProjectID%3D${PROJECT_ID}&page=1&page_size=100" | jq -r --arg suffix "+${ROBOT_NAME}" '[.[] | select(.name | endswith($suffix))][0].id // empty')"
    [[ -z "$ROBOT_ID" ]] || curl -sS --fail-with-body -u "$AUTH" -X DELETE "$API/robots/$ROBOT_ID"
    kubectl -n "$APP" delete serviceaccount github-deployer --ignore-not-found
    kubectl -n "$APP" delete rolebinding github-deployer --ignore-not-found
    kubectl -n "$APP" delete role github-deployer --ignore-not-found
    echo "Revoked Harbor robot and Kubernetes service account. Remove stored repository secrets too."
    ;;
  *) echo "Action must be create, rotate, or revoke" >&2; exit 1 ;;
esac
