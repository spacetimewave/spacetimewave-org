# Spacetimewave organization infrastructure

This repository manages **Spacetimewave** organization-level infrastructure with OpenTofu across AWS Organizations and Cloudflare. The Windows VPS remains a separate non-production environment for PoC services; it appears in the architecture below and has its own setup guide under `infrastructure/onprem/`.

- **AWS Organizations**, where the root account contains organizational units (OUs) and accounts for production workloads.

- **Cloudflare**, which hosts DNS for the organization domain.

The OpenTofu state backend resources used to provision this foundation also live in the AWS root account.

## Architecture

The diagram distinguishes the public request path from infrastructure management. AWS account workloads shown below are examples; their application resources are managed in separate repositories. The on-premises Kubernetes setup is operated on the Windows VPS and is not provisioned by this repository. For an on-prem request, DNS resolves the public hostname to Cloudflare; Cloudflare routes the request over the named tunnel to the VPS connector, which forwards it to NGINX and then to the selected application Service and pod. The response follows the established tunnel connection back to the user.

```mermaid
flowchart LR
  User[User / browser]

  subgraph CF[Cloudflare account]
    DNS[Cloudflare DNS zone\npublic hostname records]
    Edge[Cloudflare edge / Tunnel service]
    Tunnel[Named cloudflared tunnel]
    DNS -->|resolves hostname| Edge
    Edge <-->|encrypted tunnel connection| Tunnel
  end

  subgraph AWS[AWS Organization]
    Root[Management / root account\nOrganization owner]
    subgraph Base[Organization provisioning foundation in root account]
      State[S3 OpenTofu state bucket\nversioning · encryption · lock file]
      OIDC[GitHub Actions OIDC role]
    end
    subgraph OUs[Organization units]
      CustomerOU[Customers OU\nclient OUs]
      WorkloadOU[Workloads OU\nExternal / Internal]
    end
    subgraph Member[Example client or production workload account]
      CFN[CloudFront]
      S3[S3 application assets]
      EC2[EC2 / application compute]
      K8s[Kubernetes or container services]
    end
    Root --> OUs
    CustomerOU --> Member
    WorkloadOU --> Member
  end

  subgraph VPS[Windows hosted VPS · non-production / PoC]
    Connector[cloudflared connector]
    Ingress[NGINX Kubernetes pod\nfront door / hostname routing]
    subgraph Cluster[Single-node Kubernetes cluster]
      AppA[Example app pod A]
      AppB[Example app pod B]
      Other[Other internal services]
    end
    Connector --> Ingress
    Ingress --> AppA
    Ingress --> AppB
    Ingress --> Other
  end

  User -->|1 · HTTPS request| DNS
  Edge -->|2 · route to tunnel| Tunnel
  Tunnel -->|3 · forwards to local NGINX origin| Connector
  Connector --> Ingress
  Ingress -->|4 · service request| AppA
  Ingress -->|4 · service request| AppB
  Ingress -->|4 · service request| Other
  AppA -. response via NGINX and tunnel .-> User
  AppB -. response via NGINX and tunnel .-> User
  Other -. response via NGINX and tunnel .-> User

  GH[GitHub Actions\norganization pipeline] -->|OIDC credentials| OIDC
  GH -->|tofu init / plan / apply| State
  GH -. manages organization OUs and accounts .-> OUs
  GH -. manages DNS records .-> DNS
  GH -. manages named tunnel object .-> Tunnel
  WorkRepo[Separate workload repositories / pipelines]
  WorkRepo -. deploy application infrastructure .-> Member
```

**Ownership boundary:** this repository provisions the AWS Organization, OUs and member accounts, the shared OpenTofu backend and pipeline role in the management account, and the Cloudflare zone, DNS records, and named tunnel object. It does not configure application infrastructure inside member accounts or install Kubernetes, NGINX, or `cloudflared` on the VPS. Each member account's resources are managed from its own repository. The VPS runbook is in [`infrastructure/onprem/README.md`](../infrastructure/onprem/README.md).

## OpenTofu foundation and first-time setup

The OpenTofu root configuration is in `infrastructure/cloud/`. Its `aws-org` and `cloudflare-org` modules are wired from `infrastructure/cloud/org.tf`. The Cloudflare module manages both DNS and the named tunnel object. `bootstrap.tf` creates the S3 bucket used for OpenTofu state in the AWS management account. The bucket has versioning, AES-256 server-side encryption, public access blocks, object lock enabled, and `prevent_destroy`; the S3 backend uses a lock file to coordinate concurrent operations. The same account owns the AWS Organization and contains the GitHub Actions OIDC role.

The backend bucket must exist before OpenTofu can use it, so a first installation has a one-time bootstrap sequence. The foundation is already provisioned in this environment; use the local bootstrap procedure only when recreating it or setting up a new organization.

### One-time bootstrap (only if the backend does not exist)

1. Install AWS CLI and OpenTofu. Configure AWS CLI credentials for the AWS management account with permissions to create the organization, IAM OIDC role, and S3 backend resources. Use an approved IAM identity and keep credentials out of the repository.
2. From `infrastructure/cloud/`, use a protected local `prod.tfvars` with the required AWS, GitHub, Cloudflare, organization, and account settings. The file is gitignored; do not print or commit it.
3. Temporarily comment out the S3 backend block in `backend.tf` so OpenTofu uses local state. Initialize, plan, and apply locally:

   ```powershell
   tofu init
   tofu plan -var-file="prod.tfvars" -out="bootstrap.tfplan"
   tofu apply "bootstrap.tfplan"
   ```

   This first apply creates the S3 backend bucket along with the configured foundation resources. Review the plan carefully, especially account creation, which is a durable action.
4. Restore the S3 backend block in `backend.tf`, then migrate the local state to S3:

   ```powershell
   tofu init -migrate-state
   ```

   Confirm the migration prompt and verify the state with `tofu state list`. Keep a secure backup of any local state until the remote state is confirmed.
5. Add the complete, current HCL variable configuration as the GitHub Actions repository secret `PROD_TFVARS`, configure the production environment if required, and ensure the workflow's OIDC role settings match this repository. See [GitHub Actions pipeline setup](../infrastructure/cloud/docs/github-action.md).

For subsequent local operations, keep the S3 backend enabled and use `tofu init -backend-config=...` when needed. See [OpenTofu setup and state operations](../infrastructure/cloud/docs/otf.md) for prerequisites, local workflows, migration, and recovery guidance.

### AWS resources in the management account

- **S3 state backend:** durable remote state with versioning, encryption, object lock, public access blocking, and state locking. The bucket name and state key are set by configuration.
- **GitHub OIDC provider and role:** allows the repository's GitHub Actions workflow to assume the pipeline role without long-lived AWS access keys. The role is currently attached to `AdministratorAccess` because it provisions organization, IAM, S3, and Cloudflare-backed configuration; review and reduce this policy as the resource scope is refined.
- **AWS Organizations:** the organization root, built-in OUs, client OUs, and member accounts described below.

The AWS provider restricts this root module to `aws_account_id`. The Cloudflare provider uses `cloudflare_api_token`, supplied via the protected tfvars/Actions secret.

### Organization deployment pipeline

The `infrastructure.pipeline` workflow runs after a push to `main` that changes OpenTofu `.tf` files under `infrastructure/cloud/`. It invokes the reusable workflow in `.github/workflows/opentofu-plan-and-apply-tfvars.yml`, running OpenTofu from `infrastructure/cloud/`:

```mermaid
flowchart LR
  Commit[OpenTofu code merged to main\ninfrastructure/cloud] --> Trigger[GitHub Actions workflow]
  Trigger --> Plan[Plan job]
  Plan --> Vars[Materialize PROD_TFVARS\ntemporarily]
  Plan --> OIDC[Assume AWS role with GitHub OIDC]
  OIDC --> Init[tofu init\nS3 backend]
  Init --> Validate[tofu validate]
  Validate --> TofuPlan[tofu plan]
  TofuPlan --> Artifact[Short lived saved plan artifact]
  Artifact --> Env[Production environment gate / job]
  Env --> Apply[tofu apply saved plan]
  Apply --> Resources[AWS org + Cloudflare zone/DNS\n+ named tunnel object]
  Vars -. removed after job .-> Plan
```

The plan artifact is retained briefly and the apply job applies that saved plan. The tfvars file is materialized only for the job and removed in an always-run cleanup step. Treat `PROD_TFVARS`, local state, and plan files as sensitive; never put credential values in docs, logs, or commits. Documentation-only changes and changes under `infrastructure/onprem/` do not trigger this cloud pipeline. The organization pipeline does not deploy applications into member accounts.

## AWS Organization: OUs and accounts

The `aws-org` module in `infrastructure/cloud/modules/aws-org/` provisions the AWS Organization and this hierarchy:

```text
Root / management account (spacetimewave)
├── workloads
│   ├── external       Spacetimewave products for external customers
│   └── internal       Internal products and tools
└── customers
    └── <client>       One OU per client
        └── <account>  Client workload account(s)
```

Built-in and customer OUs are created in `org.tf`; accounts are created in `accounts.tf`. The root account is the management account where this repository's backend and organization pipeline role are provisioned. The provider does not create separate accounts for those foundation resources.

Add client OUs to `aws_org_customer_ous` and accounts to `aws_org_accounts` in the protected configuration (`prod.tfvars` locally and `PROD_TFVARS` in Actions). Use a stable map key for each account and a globally unique root email. `parent_ou` can name a client key or one of `customers`, `workloads`, `workloads_external`, and `workloads_internal`. The pipeline creates the OU/account after the reviewed plan is applied. AWS account creation sends setup email to the configured root address.

This repo creates and places the account only. The account's application infrastructure (for example CloudFront, S3, EC2, databases, or container services) must be provisioned by a separate workload repository and pipeline with credentials scoped to that account. Use [Logging in to an account](#logging-in-to-an-account) for console access guidance.

### Logging in to an account

For the management account, sign in with the approved IAM identity. For a member account, sign in to the management account and use **Switch role** with the member account ID and `OrganizationAccountAccessRole`. Reserve the member root user for tasks that require it. If first-time root setup is needed, use the account's configured root email to reset the password and enable MFA immediately.

### AWS organization caveats

- Enabling AWS Organizations is a durable decision; leaving the management role can require AWS Support.
- Removing an account resource from OpenTofu does not close the AWS account. Account closure is a separate manual operation, subject to AWS limits.
- Review the plan before merging changes that create accounts; the organization workflow applies automatically on `main`.
- No SCPs are currently attached. Security and shared-services OUs shown in older drafts are not implemented.

## Cloudflare DNS resources

The `cloudflare-org` module in `infrastructure/cloud/modules/cloudflare-org/` manages the Cloudflare zone, configured CNAME and TXT records, and the named `onprem` tunnel. Domain registration and registrar nameserver setup are handled separately. Configure the Cloudflare account ID, zone name, records, and tunnel secret in the protected tfvars configuration; OpenTofu code changes are planned and applied by the organization pipeline.

CNAME entries specify `name`, `content`, optional `proxied` (defaults to `false`), and optional `ttl` (defaults to automatic). The named tunnel object is managed here. Public hostname-to-origin routes are configured separately in Cloudflare; the connector runs on the VPS. See [Cloudflare token setup](../infrastructure/cloud/docs/github-action.md#create-the-cloudflare-api-token) for the API token permissions used by this repository.

## Outputs and further guides

`infrastructure/outputs.tf` exports the pipeline role ARN, AWS Organization root and OU IDs, member account IDs, and Cloudflare account ID.

- [OpenTofu setup, first-time bootstrap, and state operations](../infrastructure/cloud/docs/otf.md)
- [GitHub Actions and Cloudflare API token setup](../infrastructure/cloud/docs/github-action.md)
- [Windows VPS, Cloudflare Tunnel, and Kubernetes setup](../infrastructure/onprem/README.md)
