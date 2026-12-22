# Workload onboarding

Workload onboarding documentation for **Spacetimewave** workloads.

Choose your hosting based on the workload type:

| Workload | Hosting | Start here |
| --- | --- | --- |
| Production | AWS member account under the appropriate `workloads` OU or `customers` OU | [AWS organization](aws-org.md) and [AWS OpenTofu](aws-otf.md) |
| Non-production (or proof of concepts) | Container pod under the on-premises Windows VPS k8s cluster | This guide's [onprem runbook](#deploy-a-poc-workload-to-the-on-prem-cluster) |

## Production workloads: request an AWS account

Request the account through the organization owners. Provide:

- Workload or project name and account name.
- A globally unique root email address that the organization can control and monitor.
- Whether the workload belongs under `workloads_external` or `workloads_internal`, or `customers` with a short reason.
- Business owner, technical owner, environment, and expected use.
- Any access or networking needs that affect account setup.

The organization owners add or update the account in protected OpenTofu configuration (`aws_org_accounts`) and set its parent OU. See [AWS organization: account and OU configuration](aws-org.md). The AWS management account owns account creation, but workload repositories own application infrastructure after creation.

The owners review the OpenTofu plan and apply the organization change through the documented process in [AWS OpenTofu](aws-otf.md). Once created, use the approved IAM identity and **Switch role** with the account ID and `OrganizationAccountAccessRole` for member access. Keep the member root user for tasks that require it. See [AWS organization access boundaries](aws-org.md#boundaries-and-cautions).

## Non-production workloads: deploy to the on-prem cluster

This path assumes the VPS, WSL2, Kubernetes, Cloudflare Tunnel, ingress, and Harbor container registry have already been configured. If not, the organization owners should follow [On-premises organization](onprem-org.md) sections 1–4 to configure the VPS and shared services.

### Deploy workload to the on-prem cluster

Run the following from the repository root in Ubuntu/WSL after confirming the cluster and shared services are ready.

1. Choose an application name, Kubernetes namespace, and public hostname under `spacetimewave.com`.

    e.g. Application Name: `static`

    ```
    static.spacetimewave.com
    ```

2. Ask a cluster administrator to mavigate to the project directory on the VPS:

   ```bash
    cd /mnt/c/Javier/Companies/spacetimewave/spacetimewave-org
   ```

3. Ask a cluster administrator to provision a namespace and namespace-scoped deployment token:

    ```bash
    bash infrastructure/onprem/scripts/04-provision-app-namespace.sh static
    ```

    ```bash
    sudo apt-get update && sudo apt-get install -y curl jq kubectl skopeo
    bash infrastructure/onprem/scripts/05-workload-credentials.sh create static https://ocr.spacetimewave.com admin
    ```

   The credential script prints a project-scoped registry robot credential and a namespace-scoped token once. Save them as `CONTAINER_REGISTRY_USERNAME`, `CONTAINER_REGISTRY_PASSWORD`, and `K8S_TOKEN` in the application repository's protected secret store. The private registry project is named for the workload; its robot can push and pull only that project's repository. In `.env`, quote both registry values with single quotes; Harbor robot usernames contain `$`, which Bash expands if left unquoted.

3. Configure all deployment values, container registry and k8s cluster credentials in `infrastructure/onprem/application/.env`. Use `infrastructure/onprem/application/.env.base` as template:

   ```bash
   set -a
   source <(sed 's/\r$//' infrastructure/onprem/application/.env)
   set +a
   bash infrastructure/onprem/application/deploy.sh
   ```

   Set the following variables in `.env`:

   - `CONTAINER_REGISTRY_HOST` (for example `ocr.spacetimewave.com`), `CONTAINER_REGISTRY_USERNAME`, and `CONTAINER_REGISTRY_PASSWORD`.
   - `K8S_API_HOST`, and `K8S_TOKEN`.
   - `APP_NAME`, `APP_NAMESPACE`, and `APP_HOSTNAME`.

   Keep `.env` private and untracked; `.env.base` is a placeholder template, not a credentials file.:

    The deployment script builds and pushes `ocr.spacetimewave.com/static/application:<tag>` into the workload's `static` Harbor project, updates the namespace's registry pull secret, and applies the sample `deployment.yaml`.

    Harbor requires blob-mount source names in `project/repository` form. Docker can infer a bare source name such as `static` from local layer metadata and ask Harbor to mount a blob from it. Harbor rejects that invalid source instead of falling back to a normal layer upload. The deploy script exports a local image archive and uses Skopeo to upload it, avoiding Docker's invalid cross-repository mount request.

### Rotate and revoke workload credentials

Run the credential script as a registry administrator. `rotate` deletes and recreates the workload robot and ServiceAccount, invalidating old Harbor credentials and Kubernetes tokens, and issues fresh credentials. Replace `CONTAINER_REGISTRY_USERNAME`, `CONTAINER_REGISTRY_PASSWORD`, and `K8S_TOKEN` in protected repository secrets immediately. Tokens are requested for 720 hours; Kubernetes may issue a different lifetime. `revoke` deletes the registry robot and Kubernetes service account/RBAC; also delete the repository secrets in its hosting system.

```bash
bash infrastructure/onprem/scripts/05-workload-credentials.sh rotate static https://ocr.spacetimewave.com admin
bash infrastructure/onprem/scripts/05-workload-credentials.sh revoke static https://ocr.spacetimewave.com admin
```

To remove a registry project and all its images, use the separate project removal script. It asks you to type the project name before deleting:

```bash
bash infrastructure/onprem/scripts/06-remove-registry-project.sh static https://ocr.spacetimewave.com admin
```

### Verify isolation

Before enabling workload CI, use its registry credentials to `docker login`, push a uniquely tagged image under `ocr.spacetimewave.com/static/application`, and pull it. Confirm access to a second workload project fails. With its Kubernetes token, confirm namespace deployment API access succeeds and a request against another namespace returns forbidden. After rotation, verify the old registry credentials fail; after revocation, verify both old registry credentials and the Kubernetes token fail. These checks require the live registry and cluster and must be performed by the operator.

4. Verify the rollout and public URL:

    From any location:

    ```bash
    curl -fsS https://static.spacetimewave.com/
    ```

    Inside the VPS (only for cluster administrators)

    ```bash
    kubectl --context kind-spacetimewave -n static get deployments,pods,services,ingresses
    ```

Replace the example names (e.g.) and hostnames with values configured for the workload. Record the workload owner and operational contact.

The VPS and k8s cluster are single points of failure. Treat it as non-production even if a service is publicly reachable.
