# Windows VPS: Cloudflare Tunnel and single-node Kubernetes

This guide describes a practical non-production/PoC layout for a Windows hosted VPS: `cloudflared` runs as a Windows service, connects outbound to Cloudflare, and forwards requests to an NGINX front door. NGINX routes traffic to Kubernetes Services, which select the application pods. Keep production-ready services in the AWS workload accounts and their dedicated deployment repositories.

> This host setup is not provisioned by this repository. OpenTofu creates the Cloudflare Tunnel object; the Windows VPS, Kubernetes cluster, NGINX, and application manifests are configured and operated separately.

## Request path

```text
Browser → Cloudflare DNS/edge → Cloudflare Tunnel → cloudflared on Windows
        → NGINX ingress service → Kubernetes Service → application pod(s)
```

The connector makes an outbound connection, so the VPS does not need an inbound public port opened for application traffic. DNS records for public hostnames should target the tunnel through Cloudflare's documented tunnel routing mechanism. The tunnel-to-origin hostname/service mapping is configured in the Cloudflare dashboard or as a published application route, depending on how the tunnel is managed. Do not create a public CNAME to a private VPS address.

## 1. Prepare the Windows VPS

1. Use a supported, patched 64-bit Windows Server image with sufficient CPU, memory, and disk for the expected PoC load. Assign a static private address if the VPS network supports it.
2. Install a supported single-node Kubernetes distribution for Windows, such as a distribution designed for Windows hosts. Follow its current vendor documentation for installation, container runtime, networking, and `kubectl` setup. Kubernetes on Windows has networking and workload constraints; confirm that the selected distribution supports the container images and ingress implementation you plan to use.
3. Configure the Kubernetes cluster to expose the NGINX ingress controller on a stable host port or local address reachable from the Windows host. For a single-node PoC, a NodePort is often simplest. Restrict its firewall exposure to local/VPS interfaces and the tunnel connector.
4. Install `kubectl` and verify the node is ready:

   ```powershell
   kubectl get nodes -o wide
   kubectl get pods -A
   ```

The precise cluster installation commands vary by Windows Kubernetes distribution. Do not mix Linux-only container images or Linux-specific cluster instructions into a Windows node setup unless the selected platform explicitly supports them.

## 2. Deploy sample application services

Keep application manifests in their own deployment repository. Create a namespace, a Deployment, and an internal ClusterIP Service for each app. Replace image names, ports, and resource sizes with the application's values.

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: poc
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: hello
  namespace: poc
spec:
  replicas: 1
  selector:
    matchLabels:
      app: hello
  template:
    metadata:
      labels:
        app: hello
    spec:
      containers:
        - name: hello
          image: nginx:stable
          ports:
            - name: http
              containerPort: 80
          readinessProbe:
            httpGet:
              path: /
              port: http
            initialDelaySeconds: 2
            periodSeconds: 5
          resources:
            requests:
              cpu: 50m
              memory: 64Mi
            limits:
              cpu: 250m
              memory: 256Mi
---
apiVersion: v1
kind: Service
metadata:
  name: hello
  namespace: poc
spec:
  type: ClusterIP
  selector:
    app: hello
  ports:
    - name: http
      port: 80
      targetPort: http
```

Apply from the deployment repository:

```powershell
kubectl apply -f .\hello.yaml
kubectl -n poc get deployments,pods,services
```

For other services, use a unique Deployment and Service name/label, and keep each workload's config, probes, resource requests/limits, secrets, and persistent storage needs in its own manifests. Use Kubernetes Secrets or an external secret store for sensitive application values; avoid plain-text secrets in committed YAML.

## 3. Deploy NGINX as the front door

Run NGINX in the cluster and expose it using a stable NodePort reachable from the Windows host. Configure NGINX with upstreams pointing at Kubernetes Service DNS names. Example ConfigMap for two apps:

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: nginx-routes
  namespace: edge
data:
  default.conf: |
    server {
      listen 8080;
      server_name app1.example.com;
      location / {
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $http_x_forwarded_proto;
        proxy_pass http://hello.poc.svc.cluster.local:80;
      }
    }

    server {
      listen 8080;
      server_name app2.example.com;
      location / {
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $http_x_forwarded_proto;
        proxy_pass http://another-app.poc.svc.cluster.local:80;
      }
    }
```

Create the `edge` namespace and deploy NGINX with the ConfigMap mounted at `/etc/nginx/conf.d/default.conf`. This illustrative manifest runs NGINX on port 8080 and exposes it through NodePort 30080:

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: edge
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: nginx
  namespace: edge
spec:
  replicas: 1
  selector:
    matchLabels:
      app: nginx
  template:
    metadata:
      labels:
        app: nginx
    spec:
      containers:
        - name: nginx
          image: nginx:stable
          ports:
            - name: http
              containerPort: 8080
          volumeMounts:
            - name: routes
              mountPath: /etc/nginx/conf.d/default.conf
              subPath: default.conf
              readOnly: true
      volumes:
        - name: routes
          configMap:
            name: nginx-routes
---
apiVersion: v1
kind: Service
metadata:
  name: nginx
  namespace: edge
spec:
  type: NodePort
  selector:
    app: nginx
  ports:
    - name: http
      port: 80
      targetPort: 8080
      nodePort: 30080
```

Apply the route ConfigMap and this manifest after the app Service exists. The tunnel origin can then point to the Windows host's local NGINX NodePort, for example `http://127.0.0.1:30080`, if the cluster networking makes that port reachable on loopback. Otherwise use the host's private node address and restrict access with Windows Firewall.

Before exposing it through the tunnel, validate NGINX locally from the Windows host:

```powershell
curl.exe -H "Host: app1.example.com" http://127.0.0.1:30080/
kubectl -n edge logs deployment/nginx
```

If the chosen Windows Kubernetes distribution does not support a Linux NGINX container on a Windows worker, run a Windows-compatible NGINX image or put the ingress proxy on the Windows host and proxy to a cluster service. Select one supported deployment model and test connectivity before configuring the tunnel.

## 4. Configure and run `cloudflared`

The named `onprem` tunnel is created by the `cloudflare-org` OpenTofu module using `onprem_cloudflare_tunnel_secret`. That value is the tunnel object's secret used when OpenTofu creates it; the connector token used by `cloudflared tunnel run --token` is a separate credential generated for a connector. Retrieve/create a connector token for this named tunnel through Cloudflare's dashboard or approved API workflow. Store it as a protected secret; do not assume the OpenTofu tunnel secret can be used as a connector token. Do not commit the connector token or print it in logs.

Install `cloudflared` on the VPS using Cloudflare's current Windows installation instructions. For an initial foreground test, place the connector token in a process environment variable in a restricted PowerShell session and run:

```powershell
$env:CLOUDFLARED_TUNNEL_TOKEN = "<connector-token>"
cloudflared.exe tunnel --no-autoupdate run --token $env:CLOUDFLARED_TUNNEL_TOKEN
```

After confirming the tunnel is healthy, install it as a Windows service using Cloudflare's supported service installation method. Configure the service to start automatically and retrieve the token from a secure machine-level secret store or protected service configuration. Avoid embedding the token in a committed script, command history, or broadly readable environment setting. Restrict the Windows service account and filesystem permissions.

In Cloudflare's tunnel dashboard (or its supported configuration mechanism), configure each public hostname route to the NGINX origin, such as:

```text
app1.example.com  →  http://127.0.0.1:30080
app2.example.com  →  http://127.0.0.1:30080
```

These are illustrative mappings. Define the actual hostname-to-origin routes in the Cloudflare tunnel configuration/dashboard, then make sure the NGINX `server_name` entries match. The Cloudflare module in `infrastructure/cloud/` creates the tunnel object, but does not define public hostname ingress routes or install a connector. For exact command flags and service behavior, use Cloudflare's current [cloudflared Windows documentation](https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/downloads/).

## 5. Operate and troubleshoot

- Confirm connector status in the Cloudflare dashboard and Windows Services.
- Check the NGINX endpoint locally before debugging the tunnel; then check tunnel health and hostname routing.
- Use `kubectl -n <namespace> get pods,services,endpoints` and inspect pod logs/readiness when an upstream is unavailable.
- Add a new app by deploying its Deployment and Service, adding an NGINX route, and adding a Cloudflare public hostname route to the same NGINX origin.
- Keep Windows, Kubernetes, container images, and `cloudflared` updated. Back up persistent application data and configuration.
- A single Windows VPS and single-node cluster have no host-level high availability. Use them for PoCs and non-production only.
