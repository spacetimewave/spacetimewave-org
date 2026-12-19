# AWS OpenTofu: repository setup and application

This guide covers how this repository uses OpenTofu for the AWS organization foundation and its Cloudflare module. The root configuration is `infrastructure/cloud/`; the `aws-org` and `cloudflare-org` modules are wired from `org.tf`.

## Managed foundation

- `bootstrap.tf` defines the S3 state bucket in the AWS management account. It uses versioning, encryption, public access blocks, object lock, and `prevent_destroy`; the S3 backend uses a lock file.
- The AWS provider is restricted to `aws_account_id`.
- The management account contains the AWS Organization and GitHub OIDC pipeline role. The role currently has `AdministratorAccess`; see the [pipeline guide](github-action.md) for workflow behavior and permissions.
- `PROD_TFVARS` provides protected variable values in CI. Keep the local `prod.tfvars` protected and ignored.

## First-time bootstrap

The remote backend must exist before OpenTofu can initialize against it. The foundation is already provisioned in the current environment; use the local bootstrap only when recreating it or setting up a new organization.

1. Install AWS CLI and OpenTofu, Create an root AWS Account, then configure an approved IAM identity for the root management account. Do not store access keys in the repository.
2. From `infrastructure/cloud/`, create a protected `prod.tfvars` with current values.
3. Temporarily comment out the S3 backend block in `backend.tf`, then initialize and apply locally:

   ```powershell
   tofu init
   tofu plan -var-file="prod.tfvars" -out="bootstrap.tfplan"
   tofu apply "bootstrap.tfplan"
   ```

   Review the plan, especially account creation.

4. Restore the backend block and migrate local state to S3:

   ```powershell
   tofu init -migrate-state
   tofu state list
   ```

   Confirm the migration prompt and retain a secure local backup until remote state is verified.

5. Configure the GitHub Actions `PROD_TFVARS` secret with the complete current HCL variable configuration. Follow the [OpenTofu pipeline](otf-pipeline.md) setup.

For later local operations, not recommended, keep the S3 backend enabled and use the repository's configured backend settings. See [OpenTofu guide](otf.md) for best practices.

## Lifecycle

Changes merged to `main` that modify OpenTofu `.tf` files under `infrastructure/cloud/` trigger plan and apply. The pipeline does not deploy application resources to member accounts. Review [AWS organization](aws-org.md) for account ownership, [Cloudflare organization](cloudflare-org.md) for the DNS zone and tunnel resources, and [OpenTofu pipeline](otf-pipeline.md) for the GitHub Action workflow and secret setup.
