# Cloudflare organization

The `cloudflare-org` module in `infrastructure/cloud/modules/cloudflare-org/` manages the Cloudflare DNS zone, configured CNAME and TXT records, and the `onprem` tunnel. The repository receives the account ID, zone name, records, API token, and tunnel secret through protected OpenTofu variables.

## Ownership boundary

- This repository manages the zone resources andunnel object through OpenTofu.
- Domain registration and registrar nameserver setup happen separately.
- Public hostname-to-origin routes and the `cloudflared` connector are configured and operated separately; creating the tunnel object does not install a connector or define its origin routes.
- DNS records can be configured as CNAME entries with `name`, `content`, optional `proxied` (default `false`), and optional `ttl` (default automatic).

Scope the Cloudflare API token to the specific account and zone and grant only the permissions needed by the configured resources. See [OpenTofu pipeline setup](otf-pipeline.md#create-the-cloudflare-api-token) for token configuration. The [on-premises runbook](onprem-org.md) explains the tunnel configuration and how it routes traffic into the VPS services with wildcard app routing.
