#!/usr/bin/env bash
set -euo pipefail
: "${BASE_DOMAIN:?Set BASE_DOMAIN, e.g. spacetimewave.com}"
: "${CONTAINER_REGISTRY_DOMAIN:?Set CONTAINER_REGISTRY_DOMAIN, e.g. ocr.spacetimewave.com}"
: "${K8S_API_DOMAIN:?Set K8S_API_DOMAIN, e.g. k8s.spacetimewave.com}"
: "${CONTAINER_REGISTRY_ADMIN_PASSWORD:?Set a strong CONTAINER_REGISTRY_ADMIN_PASSWORD}"

kubectl config use-context kind-spacetimewave
if ! command -v helm >/dev/null; then
  curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
fi
helm repo add traefik https://traefik.github.io/charts --force-update
helm repo add harbor https://helm.goharbor.io --force-update
helm repo update
helm upgrade --install traefik traefik/traefik --version 43.3.1 --namespace edge --create-namespace \
  --set service.spec.type=NodePort --set ports.web.nodePort=30080 --set ports.websecure.nodePort=30443
kubectl -n edge rollout status deployment/traefik --timeout=5m

kubectl create namespace registry --dry-run=client -o yaml | kubectl apply -f -
helm upgrade --install registry harbor/harbor --namespace registry --version 1.17.2 \
  --set expose.type=ingress --set expose.ingress.hosts.core="${CONTAINER_REGISTRY_DOMAIN}" \
  --set expose.ingress.className=traefik --set expose.tls.enabled=false \
  --set externalURL="https://${CONTAINER_REGISTRY_DOMAIN}" \
  --set harborAdminPassword="${CONTAINER_REGISTRY_ADMIN_PASSWORD}" \
  --set persistence.enabled=true --set persistence.persistentVolumeClaim.registry.size=20Gi \
  --set persistence.persistentVolumeClaim.jobservice.size=5Gi \
  --set persistence.persistentVolumeClaim.database.size=5Gi \
  --set persistence.persistentVolumeClaim.redis.size=1Gi \
  --set persistence.persistentVolumeClaim.trivy.size=5Gi
unset CONTAINER_REGISTRY_ADMIN_PASSWORD
kubectl -n registry rollout status deployment/registry-harbor-core --timeout=10m
kubectl -n registry rollout status deployment/registry-harbor-registry --timeout=10m
cat <<EOF
Harbor is ready at https://${CONTAINER_REGISTRY_DOMAIN}. Create one private project per workload,
then run the workload credential scripts as a Harbor administrator. Configure Cloudflare Tunnel routes:
  *.${BASE_DOMAIN} -> http://localhost:80 (Application routes)
  ${CONTAINER_REGISTRY_DOMAIN} -> http://localhost:80 (Harbor Container Registry API)
  ${K8S_API_DOMAIN} -> https://localhost:6443 (Kubernetes API)
EOF
