variable "cloudflare_account_id" {
  description = "Cloudflare account ID used to create the on-premises Cloudflare Tunnel."
  type        = string
}

variable "tunnel_secret" {
  description = "Secret used by the on-premises Cloudflare Tunnel. Supply through a secure variable source."
  type        = string
  sensitive   = true
}
