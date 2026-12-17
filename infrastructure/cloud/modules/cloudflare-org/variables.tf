variable "account_id" {
  description = "Cloudflare account ID for resources managed by the Cloudflare organization module."
  type        = string
}

variable "zone_name" {
  description = "Cloudflare zone name whose DNS records are managed."
  type        = string
}
variable "cnames" {
  description = "CNAME records to manage in the Cloudflare zone."
  type = list(object({
    name    = string
    content = string
    proxied = optional(bool, false)
    ttl     = optional(number, 1)
  }))
}

variable "txt_records" {
  description = "TXT records to manage in the Cloudflare zone."
  type = list(object({
    name    = string
    content = string
    ttl     = optional(number, 1)
  }))
}

variable "tunnel_secret" {
  description = "Secret used to create the Cloudflare Tunnel managed by this module."
  type        = string
  sensitive   = true
}
