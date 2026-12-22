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
cloudflare_api_token  = "..." # TO BE FILLED WITH ACTUAL SECRET
cloudflare_zone_name  = "spacetimewave.com"
cloudflare_cnames = [
  {
    name    = "spacetimewave.com"
    content = "brave-glacier-0a3a05903.5.azurestaticapps.net"
    proxied = false
    ttl     = 1
  }
]
cloudflare_txt_records = [
  {
    name    = "spacetimewave.com"
    content = "_szlvjkop75mb17ra1x6gftanzaqu4xp"
    ttl     = 1
  }
]
cloudflare_tunnel_secret = "..." # TO BE FILLED WITH ACTUAL SECRET
cloudflare_tunnel_name   = "onprem"
cloudflare_tunnel_ingress_rules = [
  {
    hostname = "ocr.spacetimewave.com"
    service  = "http://localhost:80"
  },
  {
    hostname = "k8s.spacetimewave.com"
    service  = "https://localhost:6443"
    no_tls_verify = true
  },
  {
    hostname = "*.spacetimewave.com"
    service  = "http://localhost:80"
  }

]
