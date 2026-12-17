# OpenTofu setup and state operations

This guide covers the OpenTofu root module in `infrastructure/cloud/`, its AWS S3 backend, and the one-time bootstrap required before GitHub Actions can manage it. The organization foundation is already provisioned; use bootstrap steps only when creating a new copy. See [the organization overview](../../../docs/spacetimewave-org.md) for the architecture and resource boundaries.

## Root module resources

The root configuration in `infrastructure/cloud/` uses two modules:

- `modules/aws-org`: AWS Organizations, OUs, and member accounts.
- `modules/cloudflare-org`: Cloudflare zone, CNAME/TXT records, and the named `onprem` tunnel.

It also provisions the S3 state bucket and GitHub Actions OIDC role in the AWS Organizations management account. The backend bucket has versioning, AES-256 encryption, public access blocking, object lock, and `prevent_destroy`; the S3 backend uses a lock file.

## Prerequisites and secure configuration

Install OpenTofu and AWS CLI. Authenticate the AWS CLI as an approved IAM identity in the AWS management account with permissions to create the S3 backend, IAM OIDC provider and role, AWS Organizations resources, and accounts. Avoid using root credentials or long-lived access keys for routine work.

Create a protected `infrastructure/cloud/prod.tfvars` based on `infrastructure/cloud/variables.tf`. It contains identifiers and secrets such as the Cloudflare API token and tunnel secret. This file is gitignored. Never commit it, print its contents in logs, or copy live values into documentation.

```powershell
aws --version
tofu version
aws sts get-caller-identity
```

Confirm the caller identity is the intended management account before applying.

## First-time bootstrap: local state, then S3 state

The root configuration has an S3 backend block in `backend.tf`. For the first apply only, temporarily comment out that block so OpenTofu uses local state. Keep the S3 bucket resources in `bootstrap.tf` enabled.

From the repository root:

```powershell
Set-Location infrastructure/cloud
tofu init
tofu validate
tofu plan -var-file="prod.tfvars" -out="bootstrap.tfplan"
tofu apply "bootstrap.tfplan"
```

Review the plan before applying. It may create the AWS Organization, member accounts, Cloudflare zone and tunnel, and the state backend. Account creation is durable. Protect the local state and plan file.

After the bucket exists, restore the backend block and migrate local state to S3:

```powershell
tofu init -migrate-state
tofu state list
tofu plan -var-file="prod.tfvars"
```

Confirm the state migration prompt. The subsequent plan should not recreate resources created during bootstrap. Keep a secure local backup until remote state is confirmed, then remove local copies safely. Do not delete the S3 bucket; it contains the authoritative state.

## Normal local plan and apply

Keep the S3 backend enabled. Backend configuration is supplied at init time because backend blocks cannot reference ordinary OpenTofu variables:

```powershell
Set-Location infrastructure/cloud
tofu init `
  -backend-config="bucket=<state-bucket-name>" `
  -backend-config="key=<state-object-key>" `
  -backend-config="region=<aws-region>"
tofu validate
tofu plan -var-file="prod.tfvars" -out="prod.tfplan"
tofu apply "prod.tfplan"
```

Use the configured bucket, key, and region values. Treat saved plans as sensitive artifacts.

## GitHub Actions pipeline

The pipeline expects the S3 backend and OIDC role to exist and the repository Actions secret `PROD_TFVARS` to contain the current HCL variable configuration. The workflow initializes and runs OpenTofu from `infrastructure/cloud/`. See [the pipeline guide](./github-action.md) for secret setup and Cloudflare token permissions.

The workflow runs on pushes to `main` that change OpenTofu `.tf` files under `infrastructure/cloud/`. Its plan job initializes the S3 backend, validates, and creates a saved plan; the production apply job applies that same plan. GitHub Actions assumes the AWS role through OIDC. It does not deploy applications into member accounts.

## State migration and recovery

- Before changing backend configuration, take a protected backup with `tofu state pull` and verify the bucket and object key.
- Use `tofu init -migrate-state` when moving local state to S3. Do not start with an empty backend when resources are already managed.
- The state bucket has `prevent_destroy = true`. Treat it as long-lived infrastructure.
- Do not manually edit or delete the S3 state and lock objects.
- If a migration reports unexpected state, stop and inspect before applying. Do not apply against an empty state to work around migration errors.
- Removing an account resource from configuration does not close that AWS account.

## Editor support

Install OpenTofu and the official OpenTofu VS Code extension. From the repository root, initialize the configured root and modules:

```powershell
npm run tofu:init
```

This prepares provider schemas for editor support; it does not replace state bootstrap or plan review.
