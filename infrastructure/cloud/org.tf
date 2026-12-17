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

  account_id    = var.cloudflare_account_id
  zone_name     = var.cloudflare_zone_name
  cnames        = var.cloudflare_cnames
  txt_records   = var.cloudflare_txt_records
  tunnel_secret = var.cloudflare_tunnel_secret
}

# Preserve the existing tunnel instead of replacing it when its resource moves
# from the old on-prem module into the Cloudflare organization module.
moved {
  from = module.onprem_org.cloudflare_zero_trust_tunnel_cloudflared.onprem
  to   = module.cloudflare_org.cloudflare_zero_trust_tunnel_cloudflared.onprem
}

# -------------------------------------------------- #
# -------------- Azure Organization ---------------- #
# -------------------------------------------------- #
# ...
