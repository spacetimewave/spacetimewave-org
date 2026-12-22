# Cloudflare organization

The `cloudflare-org` module in `infrastructure/cloud/modules/cloudflare-org/` manages the Cloudflare DNS zone, configured CNAME and TXT records, the named tunnel, and its published routes.

## Ownership boundary

- This repository manages the zone, tunnel, tunnel routes, and corresponding DNS records through OpenTofu.
- Domain registration and registrar nameserver setup happen separately.
- The `cloudflared` connector is installed and operated separately on the VPS.
- DNS records can be configured as CNAME entries with `name`, `content`, optional `proxied` (default `false`), and optional `ttl` (default automatic).

Scope the Cloudflare API token to the specific account and zone and grant only the permissions needed by the configured resources. See [OpenTofu pipeline setup](otf-pipeline.md#create-the-cloudflare-api-token) for token configuration. The [On-premises Org](onprem-org.md) explains the VPS setup, the tunnel configuration, the on-premises service deployments, and how the traffic is routed into the VPS services.
