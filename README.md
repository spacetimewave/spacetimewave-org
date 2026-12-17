# Spacetimewave Organization

This repository creates and manages Spacetimewave organization-level infrastructure resources.

AWS and Cloudflare resources are provisioned with OpenTofu. The on-premises Windows VPS and Kubernetes services are configured separately using the [VPS guide](infrastructure/onprem/README.md).

- [AWS Organization](docs/spacetimewave-org.md): AWS org resources are managed in `infrastructure/cloud/modules/aws-org/`.

- [Cloudflare Organization](docs/spacetimewave-org.md): DNS and the named tunnel are managed in `infrastructure/cloud/modules/cloudflare-org/`.

- [On-premises VPS guide](infrastructure/onprem/README.md): manual setup for the Windows VPS, Kubernetes, NGINX, and Cloudflare Tunnel connector.

## Documentation

- [GitHub Action pipeline](infrastructure/cloud/docs/github-action.md)
- [OpenTofu guide](infrastructure/cloud/docs/otf.md)
