#!/usr/bin/env bash
set -euo pipefail

APP_NAMESPACE="${1:?Usage: 04-provision-app-namespace.sh <app-namespace>}"
if [[ ! "$APP_NAMESPACE" =~ ^[a-z0-9]([-a-z0-9]*[a-z0-9])?$ ]]; then
  echo "Namespace must be a lowercase DNS label." >&2
  exit 1
fi

kubectl create namespace "$APP_NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -
kubectl -n "$APP_NAMESPACE" apply -f - <<EOF
apiVersion: v1
kind: ServiceAccount
metadata:
  name: github-deployer
---
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: github-deployer
rules:
  - apiGroups: [""]
    resources: ["secrets"]
    resourceNames: ["registry-credentials"]
    verbs: ["get", "patch"]
  - apiGroups: [""]
    resources: ["services"]
    verbs: ["get", "list", "create", "patch"]
  - apiGroups: [""]
    resources: ["pods", "events"]
    verbs: ["get", "list", "watch"]
  - apiGroups: ["apps"]
    resources: ["deployments"]
    verbs: ["get", "list", "watch", "create", "patch"]
  - apiGroups: ["networking.k8s.io"]
    resources: ["ingresses"]
    verbs: ["get", "list", "create", "patch"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: github-deployer
subjects:
  - kind: ServiceAccount
    name: github-deployer
    namespace: ${APP_NAMESPACE}
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: Role
  name: github-deployer
EOF

echo "Create a 30-day deployment token and store it as the protected K8S_TOKEN secret in the app repository:"
kubectl -n "$APP_NAMESPACE" create token github-deployer --duration=720h
echo "Token is namespace-scoped. Rotate it before expiry; do not put it in workflow logs or source control."
