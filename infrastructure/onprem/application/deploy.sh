#!/usr/bin/env bash
set -euo pipefail
: "${APP_NAME:=example}"
: "${APP_NAMESPACE:?Set APP_NAMESPACE to the pre-provisioned Kubernetes namespace}"
: "${APP_HOSTNAME:?Set APP_HOSTNAME to the public hostname for this app}"
: "${CONTAINER_REGISTRY_HOST:?Set CONTAINER_REGISTRY_HOST to the registry hostname}"
: "${CONTAINER_REGISTRY_USERNAME:?Set CONTAINER_REGISTRY_USERNAME}"
: "${CONTAINER_REGISTRY_PASSWORD:?Set CONTAINER_REGISTRY_PASSWORD}"
: "${K8S_API_HOST:?Set K8S_API_HOST to the Kubernetes API host}"
: "${K8S_TOKEN:?Set K8S_TOKEN to the namespace-scoped deployment token}"
: "${GITHUB_SHA:=$(git rev-parse --short HEAD)}"

for tool in docker skopeo curl base64 sed awk grep head tr; do
  command -v "$tool" >/dev/null || { echo "Missing required tool: $tool" >&2; exit 1; }
done

APP_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
IMAGE="${CONTAINER_REGISTRY_HOST}/${APP_NAME}/application:${GITHUB_SHA}"
TMP_DIR="$(mktemp -d)"
BUILDER="onprem-${APP_NAME}-$$"
cleanup() {
  docker buildx rm "$BUILDER" >/dev/null 2>&1 || true
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT
umask 077
export DOCKER_CONFIG="$TMP_DIR/docker-config"
mkdir -p "$DOCKER_CONFIG"

# Harbor expects blob-mount source names in project/repository form, but
# Docker's layer metadata can make it request a mount from only the project
# (`static`). Harbor rejects that invalid source instead of falling back to
# uploading the layer. Exporting an archive and copying it with Skopeo avoids
# Docker's invalid cross-repository mount request.
docker buildx create --name "$BUILDER" --driver docker-container >/dev/null
docker buildx build --builder "$BUILDER" --no-cache --pull --provenance=false \
  --output "type=docker,dest=$TMP_DIR/image.tar" \
  --tag "spacetimewave/${APP_NAME}:${GITHUB_SHA}" "$APP_DIR"
printf '%s' "$CONTAINER_REGISTRY_PASSWORD" | skopeo login \
  --authfile "$TMP_DIR/registry-auth.json" \
  --username "$CONTAINER_REGISTRY_USERNAME" --password-stdin "$CONTAINER_REGISTRY_HOST"
skopeo copy --authfile "$TMP_DIR/registry-auth.json" \
  "docker-archive:$TMP_DIR/image.tar" "docker://${IMAGE}"

API_URL="https://${K8S_API_HOST}"
CURL_API=(curl --silent --show-error --fail-with-body --location --max-redirs 3
  -H "Authorization: Bearer ${K8S_TOKEN}")
NAMESPACE_URL="${API_URL}/api/v1/namespaces/${APP_NAMESPACE}"

ready=0
last_error=''
for _ in $(seq 1 30); do
  if response="$("${CURL_API[@]}" "${API_URL}/apis/apps/v1/namespaces/${APP_NAMESPACE}/deployments" 2>&1)"; then
    ready=1
    break
  else
    last_error="$response"
  fi
  sleep 2
done
if [[ "$ready" -ne 1 ]]; then
  printf 'Could not reach/authenticate to Kubernetes at %s. Check the HTTPS route and namespace token. Last response:\n%s\n' \
    "$K8S_API_HOST" "$last_error" >&2
  exit 1
fi

REGISTRY_AUTH="$(printf '%s' "${CONTAINER_REGISTRY_USERNAME}:${CONTAINER_REGISTRY_PASSWORD}" | base64 | tr -d '\n')"
DOCKER_CONFIG_JSON="$(printf '{"auths":{"%s":{"auth":"%s"}}}' "$CONTAINER_REGISTRY_HOST" "$REGISTRY_AUTH")"
DOCKER_CONFIG_B64="$(printf '%s' "$DOCKER_CONFIG_JSON" | base64 | tr -d '\n')"
SECRET_JSON="$(printf '{"apiVersion":"v1","kind":"Secret","metadata":{"name":"registry-credentials","namespace":"%s"},"type":"kubernetes.io/dockerconfigjson","data":{".dockerconfigjson":"%s"}}' "$APP_NAMESPACE" "$DOCKER_CONFIG_B64")"
"${CURL_API[@]}" -X PATCH -H 'Content-Type: application/apply-patch+yaml' \
  --data-binary "$SECRET_JSON" \
  "${NAMESPACE_URL}/secrets/registry-credentials?fieldManager=onprem-deploy&force=true" >/dev/null

sed \
  -e "s|\${APP_NAME}|${APP_NAME}|g" \
  -e "s|\${APP_HOSTNAME}|${APP_HOSTNAME}|g" \
  -e "s|\${IMAGE}|${IMAGE}|g" \
  "$APP_DIR/deployment.yaml" > "$TMP_DIR/rendered.yaml"

while IFS= read -r -d '' manifest; do
  kind="$(sed -n 's/^kind: *//p' <<< "$manifest" | head -n 1)"
  name="$(sed -n 's/^  name: *//p' <<< "$manifest" | head -n 1)"
  case "$kind" in
  Deployment) resource=deployments; group_path=/apis/apps/v1 ;;
    Service) resource=services; group_path=/api/v1 ;;
    Ingress) resource=ingresses; group_path=/apis/networking.k8s.io/v1 ;;
    *) echo "Unsupported manifest kind: ${kind}" >&2; exit 1 ;;
  esac
  "${CURL_API[@]}" -X PATCH -H 'Content-Type: application/apply-patch+yaml' \
    --data-binary "$manifest" \
    "${API_URL}${group_path}/namespaces/${APP_NAMESPACE}/${resource}/${name}?fieldManager=onprem-deploy&force=true" >/dev/null
done < <(awk 'BEGIN { RS="---[[:space:]]*\n" } NF { printf "%s%c", $0, 0 }' "$TMP_DIR/rendered.yaml")

deadline=$((SECONDS + 300))
deployment=''
while (( SECONDS < deadline )); do
  deployment="$("${CURL_API[@]}" "${API_URL}/apis/apps/v1/namespaces/${APP_NAMESPACE}/deployments/${APP_NAME}")"
  if grep -q '"observedGeneration"' <<< "$deployment" && grep -q '"availableReplicas"[[:space:]]*:[[:space:]]*[1-9]' <<< "$deployment"; then break; fi
  sleep 2
done
if ! grep -q '"availableReplicas"[[:space:]]*:[[:space:]]*[1-9]' <<< "$deployment"; then
  echo "Deployment ${APP_NAME} did not become available within 5 minutes." >&2
  echo "Deployment API response (HTTP status included):" >&2
  "${CURL_API[@]}" --write-out '\nHTTP %{http_code}\n' \
    "${API_URL}/apis/apps/v1/namespaces/${APP_NAMESPACE}/deployments/${APP_NAME}" >&2 || true
  echo "Pod API status:" >&2
  "${CURL_API[@]}" --write-out '\nHTTP %{http_code}\n' \
    "${NAMESPACE_URL}/pods?labelSelector=app%3D${APP_NAME}" >&2 || true
  exit 1
fi
echo "Deployed ${IMAGE} to ${APP_HOSTNAME}"
