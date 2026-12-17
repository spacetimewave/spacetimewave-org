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
resource "cloudflare_zero_trust_tunnel_cloudflared" "onprem" {
  account_id    = var.account_id
  name          = "onprem"
  tunnel_secret = var.tunnel_secret
}
