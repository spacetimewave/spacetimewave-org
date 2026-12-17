# GitHub Actions infrastructure pipeline

## Workflow behavior

The `infrastructure.pipeline` workflow runs on pushes to `main` that change OpenTofu `.tf` files under `infrastructure/cloud/`. It calls `.github/workflows/opentofu-plan-and-apply-tfvars.yml`, which:

1. Materializes the protected `PROD_TFVARS` GitHub Actions secret as a temporary `infrastructure/cloud/prod.tfvars` file.
2. Uses GitHub OIDC to assume the AWS `pipeline-oidc-role` in the AWS Organizations management account.
3. Initializes OpenTofu with the S3 state backend, validates the configuration, and creates a saved plan.
4. Uploads the plan as a short lived artifact.
5. Runs the production environment apply job and applies that saved plan.
6. Removes the temporary tfvars file in an always-run cleanup step.

The AWS role currently has `AdministratorAccess` because this root module manages AWS Organizations, IAM, and backend resources. Review this broad permission and reduce it as the managed resource scope is refined. The organization pipeline provisions OUs/accounts and organization-level integrations; it does not deploy application resources into member accounts.

## Configure `PROD_TFVARS`

In GitHub, open **Settings → Secrets and variables → Actions → Repository secrets** and create `PROD_TFVARS`. Add the complete HCL configuration required by `infrastructure/cloud/variables.tf`. Keep the values synchronized with the protected local `infrastructure/cloud/prod.tfvars` file. Include the required AWS account and region, backend bucket and key, GitHub repository identity settings, organization/account maps, Cloudflare account and zone settings, DNS records, Cloudflare API token, and Cloudflare tunnel secret.

Example structure with placeholders only:

```hcl
aws_account_id            = "<management-account-id>"
aws_region                = "<region>"
otf_state_s3_bucket_name  = "<state-bucket-name>"
otf_state_s3_file_name    = "<state-object-key>"
github_repository         = "<organization/repository>"
github_repository_with_id = "<immutable-github-subject-prefix>"
github_repository_branch  = "main"

root_account_email = "<management-account-root-email>"
aws_org_customer_ous = {
  example_client = "example-client"
}
aws_org_accounts = {
  example_client_prod = {
    name      = "example-client-prod"
    email     = "<unique-member-account-root-email>"
    parent_ou = "example_client"
  }
}

cloudflare_account_id = "<cloudflare-account-id>"
cloudflare_api_token  = "<cloudflare-api-token>"
cloudflare_zone_name  = "<domain-name>"
cloudflare_cnames = []
cloudflare_txt_records = []

onprem_cloudflare_tunnel_secret = "<tunnel-secret>"
```

Use the real values from the approved environment only in the GitHub secret or ignored local tfvars file. Never paste secrets into a commit, issue, pull request, or workflow log. Keep plan artifacts short lived and access controlled because plans may contain sensitive values.

## Create the Cloudflare API token

1. In the Cloudflare dashboard, open **My Profile → API Tokens → Create Token → Create Custom Token**.
2. Grant account-level **Cloudflare Tunnel Read** and **Cloudflare Tunnel Edit/Write** permissions required by the tunnel resource, plus the zone and DNS permissions needed to manage the configured zone and DNS records.
3. Scope the token to the specific Cloudflare account and zone used by this repository.
4. Copy the token when Cloudflare displays it and store it as `cloudflare_api_token` in `PROD_TFVARS`.

Use the least privilege available for the Cloudflare provider resources in this configuration. Review Cloudflare's current permission names when creating the token, as dashboard labels can change. The Terraform provider documents the [Cloudflare Tunnel resource](https://registry.terraform.io/providers/cloudflare/cloudflare/latest/docs/resources/zero_trust_tunnel_cloudflared).

## First pipeline run

Before the workflow can initialize the S3 backend, the one-time local bootstrap and local-to-S3 state migration must be complete. See [OpenTofu setup](./otf.md#first-time-bootstrap-local-state-then-s3-state). Then verify:

- `PROD_TFVARS` is present and valid HCL.
- The state bucket and configured state key exist.
- The GitHub OIDC provider trust and role subject conditions match the repository and `main`/production environment claims.
- The production environment is configured as expected for the apply job.
- The Cloudflare token can manage the configured zone, DNS records, and tunnel object.

The first push that changes an OpenTofu `.tf` file under `infrastructure/cloud/` on `main` triggers plan and apply. Review workflow output and the saved plan carefully; account creation and organizational changes can have durable effects. The working directory and tfvars file are both under `infrastructure/cloud/`; documentation updates and the VPS runbook under `infrastructure/onprem/` do not trigger this workflow.
