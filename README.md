# Spacetimewave Organization

This repository creates and manages Spacetimewave Organization resources.

All the infrastructure are provisioned via OpenTofu.

- [AWS Organization](docs/spacetimewave-awsorg.md): AWS org resources are managed in `infrastructure/modules/aws-org/`.

- [Cloudflare Organization](docs/): Cloudflare org resources are managed in `infrastructure/modules/cloudflare-org/`.

- [On-premises Organization](docs/): On-premises org resources are managed in `infrastructure/modules/onprem-org/`.

## Documentation

- [GitHub Action pipeline](docs/github-action.md)
- [OpenTofu guide](docs/otf.md)
