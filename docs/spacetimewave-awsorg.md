# Spacetimewave AWS Organization

This document describes the AWS Organization structure managed by this repository, and how to operate it: logging into accounts, and onboarding a new client or a new internal/external product.

All resources described here are provisioned with OpenTofu from the `infrastructure/` root module folder and applied automatically by the `infrastructure.pipeline` GitHub Action on every merge to `main` that touches `infrastructure/**`.

AWS Organization resources live under `infrastructure/modules/aws-org/` module.

## Structure

```
Root (management account)
├─ Workloads (OU)                 → infrastructure/modules/aws-org/org.tf
│   ├─ external (OU)               spacetimewave-owned products sold externally
│   └─ internal (OU)               internal tools / products
└─ customers (OU)                 → infrastructure/modules/aws-org/org.tf
    └─ julmosport (OU)             → infrastructure/modules/aws-org/accounts.tf
        └─ julmosport-web-prod (account)
```

- **Root / management account**: named `spacetimewave`. It's the AWS account the pipeline's OIDC role runs in, it owns the AWS Organization itself (`aws_organizations_organization.this` in `infrastructure/modules/aws-org/org.tf`), and is where billing and root-level SCPs live.
- **Workloads OU**: holds spacetimewave-owned products, split into `external` (customer-facing products) and `internal` (internal tooling) sub-OUs. No accounts exist under these yet — add them the same way client accounts are added below.
- **Customers OU**: holds one sub-OU per client. Each client sub-OU holds client's AWS account(s).
- **Security** and **Shared Services** OUs (audit/log-archive, network hub, CI/CD tooling, observability) shown in the diagram above are not implemented yet — planned for later.

Every OU and account inherits any Service Control Policies (SCPs) attached at the Root. None are attached yet.

## Logging in to an account

### Management (root) account

Sign in normally at https://signin.aws.amazon.com/ with your existing IAM user/role, or as root using `root_account_email` (see `prod.tfvars`) if you ever need the actual root user (billing, closing accounts, etc.).

### A member account (e.g. a client account like `julmosport-web-prod`)

Prefer switching roles from the management account over using that account's root user — root should be reserved for actions that require it (e.g. closing the account).

1. Sign in to the **management account** console as usual.
2. Click the account name (top-right) → **Switch role**.
3. Enter:
   - **Account ID**: the member account's ID (`tofu output` — see [Outputs](#outputs) — or the Organizations console).
   - **Role name**: `OrganizationAccountAccessRole` (created automatically by AWS for every account created via Organizations).
4. You land in the member account with admin access, no root password involved.

If you do need the member account's root user (first-time setup, MFA, etc.):

1. Go to https://signin.aws.amazon.com/, choose **Root user**, and enter the account's root email (the `*_account_email` value used when the account was created).
2. New accounts created via Organizations have no root password yet — click **Forgot password?** to trigger a reset email to that same root address, then set a password from the link.
3. Sign in as root and set up MFA immediately; avoid using root for day-to-day work.

## Adding a new client (OU + account)

Add OUs and accounts to the maps in `infrastructure/prod.tfvars`. Map keys are stable identifiers used for Terraform state. Every AWS account root email must be unique.

For example, add another client OU and two accounts under it:

```hcl
aws_org_customer_ous = {
  julmosport = "julmosport"
  acme       = "acme"
}

aws_org_accounts = {
  julmosport_web_prod = {
    name      = "julmosport-web-prod"
    email     = "you+julmosport@example.com"
    parent_ou = "julmosport"
  }
}
```

`parent_ou` can be a key from `aws_org_customer_ous`, or one of `customers`, `workloads`, `workloads_external`, or `workloads_internal`. Account names typically follow `<client>-<workload>-<env>`.

Review the OpenTofu plan before merging. The pipeline applies changes to `main` and AWS sends account setup email to each account root address. See [Logging in to an account](#logging-in-to-an-account).

## Adding a new internal/external product account

To place a product account under a built-in workloads OU, add it to `aws_org_accounts` and set `parent_ou` to `workloads_external` or `workloads_internal`:

```hcl
aws_org_accounts = {
  product_prod = {
    name      = "product-prod"
    email     = "you+product@example.com"
    parent_ou = "workloads_external"
  }
}
```

`tofu output account_ids` lists the resulting account IDs keyed by these map keys.

## Deploying infrastructure into an account

This repository only manages the AWS Organization, OUs, and accounts themselves — it does not deploy workloads *into* those accounts. Once an account exists (see above), the actual infrastructure for that account (e.g. `julmosport-web-prod`) is typically managed from its own separate OpenTofu project/repository, using credentials scoped to that account.

At a high level, that project follows the same pattern as this one: OpenTofu provider/backend config, per-environment `.tfvars` files, and an `init` → `plan` → `apply` workflow, optionally automated by a pipeline. See [`otf.md`](./otf.md) for detailed step-by-step instructions to follow when setting one up (prerequisites, local vs. remote state, plan/apply/destroy).

## Outputs

`infrastructure/outputs.tf` exposes the organization root and OU IDs, plus `account_ids`, a map of created AWS account IDs keyed by the identifiers in `aws_org_accounts`.

## Caveats

- **Enabling the Organization is effectively one-way.** The management account can't easily stop being a management account — that requires AWS Support involvement, not a normal `tofu destroy`.
- **AWS accounts can't be cleanly destroyed via OpenTofu.** Removing an `aws_organizations_account` resource (or `tofu destroy`) does not delete the AWS account; accounts must be closed manually in the console, and AWS caps how many accounts you can close per rolling 12 months. Treat every account creation as a durable decision.
- **The pipeline auto-applies on merge to `main`.** Always review the `tofu plan` output on the PR before merging changes under `infrastructure/`.
