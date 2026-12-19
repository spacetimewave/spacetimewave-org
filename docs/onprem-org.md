# On-premises organization

The Windows VPS is a separately operated, non-production environment for Proof-of-Concept (PoC) services. This repository creates the named Cloudflare tunnel object, but does not provision the VPS, Kubernetes, NGINX, or the `cloudflared` connector.

## Public request path

```text
Browser → Cloudflare DNS and edge → named tunnel → cloudflared connector
        → Kubernetes Cluster → NGINX front door →  application pods
```

The connector opens an outbound tunnel connection. Cloudflare forwards the configured hostname route to the connector, which reaches the NGINX origin. NGINX routes to the relevant internal Service. Responses return through NGINX and the established tunnel connection. Do not point public DNS directly at a private VPS address.

Keep production services in AWS workload accounts with their own deployment repositories. A single Windows VPS and single-node cluster do not provide host-level high availability.

## Further reading

- [Spacetimewave architecture](spacetimewave.md)
- [Cloudflare organization ownership](cloudflare-org.md)
- [Windows VPS and Kubernetes runbook](onprem-vps.md)
