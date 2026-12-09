resource "cloudflare_zero_trust_tunnel_cloudflared" "onprem" {
  account_id    = var.cloudflare_account_id
  name          = "onprem"
  tunnel_secret = var.tunnel_secret
}