# Spacetimewave Organization

This repository creates and manages organization-level infrastructure for **Spacetimewave**.

## Documentation graph

```mermaid
flowchart TD
README[README.md] --> CONTRIBUTING[CONTRIBUTING.md]
README --> OVERVIEW[docs/spacetimewave.md]

OVERVIEW --> AWS[
docs/aws-org.md
AWS Org, OUs, accounts, access
]
OVERVIEW --> CF[
docs/cloudflare-org.md
Cloudflare Org, DNS and tunnels
]
OVERVIEW --> ONPREM[
docs/onprem-org.md
Windows VPS, WSL2 Kubernetes and runbook setup
]
OVERVIEW --> ONBOARD[
docs/workload-onboarding.md
On boarding of AWS accounts or VPS k8s pods for spacetimewave workloads.
]

AWS --> AWSOTF[
docs/aws-otf.md
backend and pipeline
]

AWSOTF --> PIPELINE[
docs/otf-pipeline.md
secret and github action setup
]
AWSOTF --> OTF[
docs/otf.md
OpenTofu best practices
]
```
