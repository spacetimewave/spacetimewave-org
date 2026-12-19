# AWS organization

The `aws-org` module in `infrastructure/cloud/modules/aws-org/` manages the AWS Organization hierarchy. The root management account also hosts this repository's shared OpenTofu backend and GitHub Actions role.

```text
Root / management account (Spacetimewave)
├── workloads
│   ├── external
│   └── internal
└── customers
    └── <client OU>
        └── <member account(s)>
```

The AWS organization is created and configured in `org.tf` in the otf root under `infrastructure/cloud`. 

Add client OUs to `aws_org_customer_ous` and accounts to `aws_org_accounts` in protected configuration. Each account needs a globally unique root email. `parent_ou` can refer to a client key or one of `customers`, `workloads`, `workloads_external`, and `workloads_internal`.

## Boundaries and cautions

- This repository creates and places accounts. Workload repositories provision application infrastructure inside them.
- Sign in to the management account with the approved IAM identity. For member access, use **Switch role** with the account ID and `OrganizationAccountAccessRole`; reserve the member root user for tasks that require it.
- Removing an account from OpenTofu does not close it. Account closure is a separate manual AWS operation.
- Organization setup is durable. Review account and OU changes in the plan before the pipeline applies them.
- No SCPs are currently attached.

Continue to [AWS OpenTofu setup](aws-otf.md) for backend and deployment details, or the [overview](spacetimewave.md) for the full system map.
