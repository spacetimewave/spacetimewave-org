# Spacetimewave organization: overview

This repository manages **Spacetimewave** organization-level infrastructure with OpenTofu and powershell. It provisions the AWS Organization, the Cloudflare Organization, the On-premises VPS, and OpenTofu backend and pipeline identity.

## Architecture and ownership

```mermaid
flowchart LR
  GH[GitHub Actions] -->|OIDC| Role[AWS management account pipeline role]
  GH -->|plan and apply| State[S3 OpenTofu state]
  GH -->|organization changes| Org[AWS Organization]
  GH -->|DNS zone, tunnels| CF[Cloudflare account]
  Org --> OUs[Workloads and customer OUs]
  OUs --> Accounts[Member accounts]
  Accounts -. applications managed by workload repos .-> Workloads[Application infrastructure]
  CF --> Edge[Cloudflare DNS and edge]
  Edge --> Tunnel[On-prem tunnel]
  Tunnel --> VPS[On-prem Windows VPS]
  VPS -. applications managed by workload repos .-> Apps[Proof-of-concept services]
```

The AWS organization structure, Cloudflare DNS zone and tunnels, On-prem VPS, remote state bucket, and GitHub OIDC role are managed here. Application resources in AWS member accounts and VPS workloads are managed separately.

## Guide map

- [AWS organization](aws-org.md) — root management account, AWS Org, OUs, member accounts, and access boundaries.
- [AWS OpenTofu](aws-otf.md) — configuration, state backend, bootstrap, and deployment lifecycle.
- [Cloudflare organization](cloudflare-org.md) — DNS zone records, tunnels and boundaries.
- [On-premises organization](onprem-org.md) — Windows VPS, WSL2 Kubernetes cluster, Cloudflare Tunnel, ingress, container registry, and CI deployments.
- [Workload onboarding](workload-onboarding.md) — On boarding of AWS accounts or VPS k8s pods for spacetimewave workloads.
- [OpenTofu pipeline](otf-pipeline.md) — github action workflow and configuration.
- [OpenTofu guide](otf.md) — best practices and general reference, separate from the repository setup.
