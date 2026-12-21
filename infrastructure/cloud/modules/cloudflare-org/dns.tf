# The domain registration is managed separately in Cloudflare Registrar. The
# cloudflare_registrar_domain resource is not compatible with this module's 
# provider version.

# DNS records are managed in Cloudflare DNS Zone.
resource "cloudflare_zone" "domain" {
  account = {
    id = var.account_id
  }

  name = var.zone_name
  type = "full"
}

resource "cloudflare_dns_record" "cnames" {
  for_each = { for record in var.cnames : record.name => record }

  zone_id = cloudflare_zone.domain.id
  name    = each.value.name
  type    = "CNAME"
  content = each.value.content
  proxied = each.value.proxied
  ttl     = each.value.ttl
}

resource "cloudflare_dns_record" "txt_records" {
  for_each = { for record in var.txt_records : record.name => record }

  zone_id = cloudflare_zone.domain.id
  name    = each.value.name
  type    = "TXT"
  content = sensitive(each.value.content)
  ttl     = each.value.ttl
}

# The tunnel belongs to the Cloudflare organization alongside its DNS zone.
moved {
  from = cloudflare_zero_trust_tunnel_cloudflared.onprem
  to   = cloudflare_zero_trust_tunnel_cloudflared.tunnel
}

resource "cloudflare_zero_trust_tunnel_cloudflared" "tunnel" {
  account_id    = var.account_id
  name          = var.tunnel_name
  tunnel_secret = var.tunnel_secret
}

locals {
  tunnel_cname = "${cloudflare_zero_trust_tunnel_cloudflared.tunnel.id}.cfargotunnel.com"
}

resource "cloudflare_zero_trust_tunnel_cloudflared_config" "tunnel_config" {
  account_id = var.account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.tunnel.id

  config = {
    ingress = concat([
      for route in var.tunnel_ingress_rules : {
        hostname = route.hostname
        service  = route.service
      }
    ], [{ service = "http_status:404" }])
  }
}

resource "cloudflare_zero_trust_access_application" "service_token_protected_routes" {
  for_each = {
    for route in var.tunnel_ingress_rules : route.hostname => route
    if route.service_token_id != null
  }

  account_id                = var.account_id
  name                      = each.value.hostname
  domain                    = each.value.hostname
  type                      = "self_hosted"
  session_duration          = "24h"
  app_launcher_visible      = false
  auto_redirect_to_identity = false

  policies = [{
    name       = "Service token authentication"
    decision   = "non_identity"
    precedence = 1
    include = [{
      service_token = { token_id = each.value.service_token_id }
    }]
  }]
}

resource "cloudflare_dns_record" "tunnel_routes" {
  for_each = { for route in var.tunnel_ingress_rules : route.hostname => route }

  zone_id = cloudflare_zone.domain.id
  name    = each.value.hostname
  type    = "CNAME"
  content = local.tunnel_cname
  proxied = true
  ttl     = 1
}
