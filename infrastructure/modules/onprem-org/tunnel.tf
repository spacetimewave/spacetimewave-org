resource "cloudflare_zero_trust_tunnel_cloudflared" "onprem" {
  account_id = var.cloudflare_account_id
  name       = "onprem"
  secret     = var.tunnel_secret
}
