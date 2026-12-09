# GitHub Action Pipeline

## Infrastructure workflow

The infrastructure workflow uses a single GitHub Action secret containing the HCL `prod.tfvars` content. The plan and apply runners write that secret to `infrastructure/prod.tfvars`, pass it to `tofu init` and `tofu plan` with `-var-file`, then remove the file. The file is never committed or uploaded as an artifact.

Create a repository Actions secret named `PROD_TFVARS` under **Settings → Secrets and variables → Actions → Repository secrets**. Paste the complete HCL contents of `infrastructure/prod.tfvars` into it, including all variables and credentials. For example:

```hcl
# --------------------------------------------- #
# --------------- OpenTofu + AWS -------------- #
# --------------------------------------------- #
aws_account_id            = "543634431649"
aws_region                = "eu-west-1"
otf_state_s3_bucket_name  = "spacetimewave-awsorg-otf-prod-euwest1-s3"
otf_state_s3_file_name    = "spacetimewave/aws/org/terraform.tfstate"
github_repository         = "spacetimewave/spacetimewave-org"
github_repository_with_id = "repo:spacetimewave@149199867/spacetimewave-org@1261335819"
github_repository_branch  = "main"

# --------------------------------------------- #
# ------------------ AWS Org ------------------ #
# --------------------------------------------- #
root_account_email = "javier.hernandezsanchez@outlook.com"
aws_org_customer_ous = {
  julmosport = "julmosport"
}

aws_org_accounts = {
  julmosport_web_prod = {
    name      = "julmosport-web-prod"
    email     = "javier.hernandezsanchez+julmosport@outlook.com"
    parent_ou = "julmosport"
  }
}

# --------------------------------------------- #
# -------------- Cloudflare Org --------------- #
# --------------------------------------------- #
cloudflare_account_id = "4e38d9aaa5b4de824a2c0d20c18a87ce"
cloudflare_api_token  = "cfut_XkY4..."

# --------------------------------------------- #
# --------------- On-premise Org -------------- #
# --------------------------------------------- #
onprem_cloudflare_tunnel_secret = "base64-lenght32B"
```

Both the local `prod.tfvars` file and `PROD_TFVARS` contain sensitive credentials; keep the local file ignored and never print its contents in workflow logs.

### Create the Cloudflare API token

1. In the [Cloudflare dashboard](https://dash.cloudflare.com/), open **My Profile → API Tokens → Create Token → Create Custom Token**.
2. Add these account permissions:
   - **Cloudflare Tunnel → Read**
   - **Cloudflare Tunnel → Edit** (Cloudflare's UI may label this **Write**)
3. Under **Account Resources**, select **Include → Specific account →** the account whose ID is set in `cloudflare_account_id` inside `PROD_TFVARS`.
4. Create the token and copy it when shown. Cloudflare displays the token value only once.
5. Put the token in the `cloudflare_api_token` field inside the `PROD_TFVARS` secret.

These permissions are for the `cloudflare_zero_trust_tunnel_cloudflared` Terraform resource in this repository. Cloudflare documents both Tunnel Read and Tunnel Write as accepted permissions for Terraform to manage this resource. See [Cloudflare's Terraform resource documentation](https://registry.terraform.io/providers/cloudflare/cloudflare/latest/docs/resources/zero_trust_tunnel_cloudflared).
