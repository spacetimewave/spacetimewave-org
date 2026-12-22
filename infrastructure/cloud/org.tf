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

  account_id           = var.cloudflare_account_id
  zone_name            = var.cloudflare_zone_name
  cnames               = var.cloudflare_cnames
  txt_records          = var.cloudflare_txt_records
  tunnel_secret        = var.cloudflare_tunnel_secret
  tunnel_name          = var.cloudflare_tunnel_name
  tunnel_ingress_rules = var.cloudflare_tunnel_ingress_rules
}


# -------------------------------------------------- #
# -------------- Azure Organization ---------------- #
# -------------------------------------------------- #
# ...

