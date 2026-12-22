# On-premises Organization: Windows VPS, WSL2, Cloudflare Tunnel, Kubernetes, and CI

This runbook sets up a single-node Kubernetes on a Windows VPS by running Ubuntu in WSL2. Docker Engine inside Ubuntu runs a `kind` Kubernetes cluster made of Linux containers. `cloudflared` runs in Ubuntu and forwards tunnel traffic to the cluster ingress. This setup is intended for Proof-of-Concept (PoC) workloads since Windows, WSL2, and the k8s cluster are single points of failure.

## Architecture

```mermaid
flowchart LR
  gha[GitHub Actions] --> edge[Cloudflare edge]
  browser[Browser] --> edge
  edge --> tunnel[Cloudflare Tunnel]
  tunnel --> cloudflared[cloudflared in Ubuntu]
  cloudflared -->|k8s.spacetimewave.com| api[Kubernetes API]
  cloudflared -->|ocr and wildcard app hostnames| traefik[Traefik ingress]
  traefik --> service[App Service]
  service --> pods[App pods]
```

Kubernetes Ingress routes application hostnames to service pods. The exact hostname `k8s.spacetimewave.com` routes HTTPS traffic to the Kubernetes API. The exact hostname `ocr.spacetimewave.com` serves Harbor, a CNCF container registry. The wildcard `*.spacetimewave.com` routes other HTTP application hostnames to Traefik, for example `<app>.spacetimewave.com`.

The tunnel, named `onprem`, is managed by this repository's Cloudflare module. The connector credential is retrieved from the Cloudflare dashboard. The connector runs on the VPS and forwards the configured hostname routes to local services. Do not expose the Kubernetes API or registry on a VPS public IP or port.

## 1. Install WSL2 and Ubuntu

Run elevated PowerShell on a supported Windows host with hardware virtualization enabled:

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\infrastructure\onprem\scripts\01-install-wsl.ps1
```

Reboot if prompted, then launch Ubuntu once and create its Linux user:

```powershell
wsl.exe -d Ubuntu
```

In Ubuntu, enable systemd for Linux services. Create `/etc/wsl.conf`:

```ini
[boot]
systemd=true
```

```bash
sudo tee /etc/wsl.conf >/dev/null <<'EOF'
[boot]
systemd=true
EOF
```

Then run `wsl --shutdown` in PowerShell, reopen Ubuntu, and verify `systemctl is-system-running`.

To start Ubuntu at Windows startup and keep systemd services alive, register a Task Scheduler task from PowerShell as the Windows user who owns the Ubuntu distro.

Set action:

```powershell
$action = New-ScheduledTaskAction -Execute "wsl.exe" -Argument "-d Ubuntu --exec /usr/bin/sleep infinity"
```

Set action trigger:

```powershell
$trigger = New-ScheduledTaskTrigger -AtLogOn
Register-ScheduledTask -TaskName "Spacetimewave WSL" -Action $action -Trigger $trigger -Description "Keep Spacetimewave Ubuntu WSL services running" -Force
```

Result: 

```powershell
TaskPath   TaskName            State
--------   --------            -----
\          Spacetimewave WSL   Ready
```

Start it with `Start-ScheduledTask -TaskName "Spacetimewave WSL"`. The task runs as that Windows user; it is not a boot-time service before sign-in.

## 2. Install `cloudflared` in Ubuntu

In Cloudflare `Networking > Tunnel`, open the existing `onprem` tunnel, and copy its Linux tunnel token. 

```
Tunnel token > eyJh...

Run cloudflared with this token, for example as TUNNEL_TOKEN in Docker or Kubernetes. Anyone with it can run this tunnel.
```

Enter your repository folder.

```bash
cd /mnt/c/Javier/Companies/spacetimewave/spacetimewave-org/infrastructure/onprem/scripts/
```

Then create the connector in Ubuntu, run:

```bash
bash /mnt/c/Javier/Companies/spacetimewave/spacetimewave-org/infrastructure/onprem/scripts/02-install-cloudflared.sh
```

The expected output: 

```bash
cloudflared.service - Cloudflare Tunnel connector
     Loaded: loaded (/etc/systemd/system/cloudflared.service; enabled; preset: enabled)
     Active: active (running) since Sat 2026-12-19 16:41:48 CET; 13ms ago
   Main PID: 10854 (cloudflared)
      Tasks: 5 (limit: 18672)
     Memory: 6.6M (peak: 6.8M)
        CPU: 11ms
     CGroup: /system.slice/cloudflared.service
             └─10854 /usr/bin/cloudflared tunnel --no-autoupdate run --token-file /etc/cloudflared/tunnel-token
```

The script installs the Cloudflare Ubuntu package and prompts for the connector token without echoing it. It stores the token in a root-readable file and creates a systemd service. Check it with `sudo systemctl status cloudflared` and confirm the connector appears healthy in Cloudflare.

Keep the WSL distro running: systemd starts `cloudflared` when Ubuntu starts, but WSL does not necessarily stay running after Windows sign-out or reboot. Configure a Windows startup task/service to start Ubuntu after host restarts. After the WSL connector is healthy and routing works, stop the old Windows connector if one is still attached to this tunnel; multiple connectors for the same tunnel can receive traffic.

## 3. Install Kubernetes in Ubuntu

This installs Docker Engine, kubectl, and kind. kind runs real Kubernetes nodes as Linux containers; it is Kubernetes, not k3s. The API listener is local to WSL on port 6443. Run in Ubuntu:

```bash
bash /mnt/c/Javier/Companies/spacetimewave/spacetimewave-org/infrastructure/onprem/scripts/03-install-kubernetes.sh
```

If the script reports that Docker group membership changed, close and reopen Ubuntu, then rerun it. Confirm the node is Ready with `kubectl get nodes -o wide`. The Kubernetes API stays bound to WSL localhost on port 6443.

## 4. Install shared services

Edit `infrastructure/onprem/scripts/.env` with the application domain, registry hostname, Kubernetes API hostname, and a strong registry administrator password. This file is ignored by Git, use `.env.base` as template. Load it and run the installer:

```bash
set -a
source <(sed 's/\r$//' infrastructure/onprem/scripts/.env)
set +a
bash infrastructure/onprem/scripts/04-install-shared-services.sh
```

The script installs Traefik ingress and Harbor with persistent registry storage in the Kubernetes `registry` namespace. Harbor advertises its public HTTPS URL for Docker token requests while Traefik forwards the ingress internally over HTTP. Set a strong initial registry administrator password in `CONTAINER_REGISTRY_ADMIN_PASSWORD` inside the `.env` file. Do not use the administrator account for workload deployment or CI.

Validate the deployment using the following commands

```bash
kubectl -n edge get pods
kubectl -n registry get pods,pvc,service,ingress
```

The OpenTofu configuration in `infrastructure/cloud/modules/cloudflare-org/` creates the tunnel's published routes and DNS records:

- `*.spacetimewave.com` → `http://localhost:80` for application hostnames.
- `ocr.spacetimewave.com` → `http://localhost:80` for the container registry.
- `k8s.spacetimewave.com` → HTTPS service `https://localhost:6443`. The tunnel skips origin certificate verification because the local kind API certificate is not publicly trusted.

The OpenTofu configuration also creates/attaches DNS for `k8s.spacetimewave.com`, `ocr.spacetimewave.com`, and wildcard DNS for `*.spacetimewave.com`. Wildcard hostnames are supported by Cloudflare Tunnel; see [Cloudflare wildcard routing](https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/do-more-with-tunnels/local-management/configuration-file/#wildcards). The Kubernetes hostname carries TCP traffic and is not an HTTP application URL.

The wildcard app route and exact `ocr.spacetimewave.com` registry route target the local Traefik listener for HTTP; Traefik routes `ocr.spacetimewave.com` to the registry Service and application hostnames to their Service pods. The Kubernetes API uses an HTTPS origin route so cloudflared speaks TLS to port 6443.

## Scripts

- `infrastructure/onprem/scripts/01-install-wsl.ps1`: install WSL2 and Ubuntu from elevated PowerShell.
- `infrastructure/onprem/scripts/02-install-cloudflared.sh`: install and enable the Linux tunnel connector.
- `infrastructure/onprem/scripts/03-install-kubernetes.sh`: install Docker, kubectl, kind, and the cluster.
- `infrastructure/onprem/scripts/04-install-shared-services.sh`: install Traefik and Harbor.
- `infrastructure/onprem/scripts/04-provision-app-namespace.sh`: create an application k8s namespace and namespace-scoped deployment identity; see [Workload onboarding](workload-onboarding.md) for workload deployment steps.
- `infrastructure/onprem/scripts/05-workload-credentials.sh`: create, rotate, and revoke per-workload Harbor and Kubernetes credentials.

Keep production workloads in AWS workload accounts. This single-host cluster is a non-production environment.
