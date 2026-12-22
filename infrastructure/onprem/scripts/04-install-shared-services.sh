#!/usr/bin/env bash
set -euo pipefail
: "${BASE_DOMAIN:?Set BASE_DOMAIN, e.g. spacetimewave.com}"
: "${CONTAINER_REGISTRY_DOMAIN:?Set CONTAINER_REGISTRY_DOMAIN, e.g. ocr.spacetimewave.com}"
: "${K8S_API_DOMAIN:?Set K8S_API_DOMAIN, e.g. k8s.spacetimewave.com}"

kubectl config use-context kind-spacetimewave
if ! command -v helm >/dev/null; then
  curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
fi
helm repo add traefik https://traefik.github.io/charts --force-update
helm repo update traefik
helm upgrade --install traefik traefik/traefik --version 43.3.1 --namespace edge --create-namespace \
  --set service.spec.type=NodePort \
  --set ports.web.nodePort=30080 \
  --set ports.websecure.nodePort=30443
kubectl -n edge rollout status deployment/traefik --timeout=5m

kubectl create namespace registry --dry-run=client -o yaml | kubectl apply -f -
sudo apt-get update
sudo apt-get install -y apache2-utils
read -r -p "Registry username for GitHub Actions: " REGISTRY_USER
read -r -s -p "Registry password: " REGISTRY_PASSWORD
echo
REGISTRY_HTPASSWD="$(printf '%s\n' "$REGISTRY_PASSWORD" | htpasswd -nBi "$REGISTRY_USER")"
unset REGISTRY_PASSWORD
kubectl -n registry create secret generic registry-auth --from-literal=htpasswd="$REGISTRY_HTPASSWD" --dry-run=client -o yaml | kubectl apply -f -
unset REGISTRY_HTPASSWD
kubectl -n registry apply -f - <<EOF
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: registry-data
spec:
  accessModes: [ReadWriteOnce]
  resources:
    requests:
      storage: 20Gi
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: registry
spec:
  replicas: 1
  selector:
    matchLabels: {app: registry}
  template:
    metadata:
      labels: {app: registry}
    spec:
      containers:
        - name: registry
          image: registry:2.8.3
          ports:
            - name: http
              containerPort: 5000
          env:
            - name: REGISTRY_STORAGE_FILESYSTEM_ROOTDIRECTORY
              value: /var/lib/registry
            - name: REGISTRY_AUTH
              value: htpasswd
            - name: REGISTRY_AUTH_HTPASSWD_REALM
              value: "Spacetimewave Registry"
            - name: REGISTRY_AUTH_HTPASSWD_PATH
              value: /auth/htpasswd
            # Traefik and Cloudflare terminate/forward HTTP. Relative upload
            # locations avoid registry clients following a proxy-generated URL
            # that drops the Authorization header on blob PUT requests.
            - name: REGISTRY_HTTP_RELATIVEURLS
              value: "true"
          volumeMounts:
            - name: data
              mountPath: /var/lib/registry
            - name: auth
              mountPath: /auth
              readOnly: true
          readinessProbe:
            tcpSocket: {port: http}
          resources:
            requests: {cpu: 100m, memory: 128Mi}
            limits: {cpu: 1, memory: 1Gi}
      volumes:
        - name: data
          persistentVolumeClaim: {claimName: registry-data}
        - name: auth
          secret: {secretName: registry-auth}
---
apiVersion: v1
kind: Service
metadata:
  name: registry
spec:
  selector: {app: registry}
  ports:
    - name: http
      port: 5000
      targetPort: http
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: registry
spec:
  ingressClassName: traefik
  rules:
    - host: ${CONTAINER_REGISTRY_DOMAIN}
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: registry
                port: {number: 5000}
EOF

kubectl -n registry rollout status deployment/registry --timeout=5m
cat <<EOF
Shared services are ready. Configure these Cloudflare Tunnel routes:
  *.${BASE_DOMAIN} -> http://localhost:80 (apps)
  ${CONTAINER_REGISTRY_DOMAIN} -> http://localhost:80 (registry)
  ${K8S_API_DOMAIN} -> https://localhost:6443 (Kubernetes API; the local API certificate is not publicly trusted)
Registry uses basic auth, allowing both push and pull. Store its credential as protected GitHub secrets.
EOF
