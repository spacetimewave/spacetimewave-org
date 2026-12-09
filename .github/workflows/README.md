# Pipelines

## GitHub Actions

The infrastructure workflow expects these repository Actions secrets:

- `CLOUDFLARE_API_TOKEN`: API token used by the Cloudflare provider.
- `ONPREM_CLOUDFLARE_TUNNEL_SECRET`: secret used to create the on-premises tunnel.

Add them under **Settings → Secrets and variables → Actions → Repository secrets**.
The plan job exposes them to OpenTofu through the corresponding `TF_VAR_` environment variables. The saved plan carries the planned values into the apply job.
