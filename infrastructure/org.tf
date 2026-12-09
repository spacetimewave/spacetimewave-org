# -------------------------------------------------- #
# --------------- AWS Organization  ---------------- #
# -------------------------------------------------- #
module "aws_org" {
  source = "./modules/aws-org"

  customer_ous = var.aws_org_customer_ous
  accounts     = var.aws_org_accounts
}

# -------------------------------------------------- #
# ------------ Cloudflare Organization ------------- #
# -------------------------------------------------- #
module "cloudflare_org" {
  source = "./modules/cloudflare-org"

  account_id = var.cloudflare_account_id
}

# -------------------------------------------------- #
# ------------ On-premises Organization ------------ #
# -------------------------------------------------- #
module "onprem_org" {
  source = "./modules/onprem-org"

  cloudflare_account_id = module.cloudflare_org.account_id
  tunnel_secret         = var.onprem_cloudflare_tunnel_secret
}

# -------------------------------------------------- #
# -------------- Azure Organization ---------------- #
# -------------------------------------------------- #
# ...
