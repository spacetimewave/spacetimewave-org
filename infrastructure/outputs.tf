output "pipeline_oidc_role_arn" {
  value       = aws_iam_role.pipeline_oidc.arn
  description = "ARN of the IAM role assumed by GitHub Action workflow."
}

output "organization_root_id" {
  value       = module.aws_org.organization_root_id
  description = "ID of the AWS Organization root."
}

output "workloads_ou_id" {
  value       = module.aws_org.workloads_ou_id
  description = "ID of the Workloads OU."
}

output "workloads_external_ou_id" {
  value       = module.aws_org.workloads_external_ou_id
  description = "ID of the Workloads/External OU."
}

output "workloads_internal_ou_id" {
  value       = module.aws_org.workloads_internal_ou_id
  description = "ID of the Workloads/Internal OU."
}

output "customers_ou_id" {
  value       = module.aws_org.customers_ou_id
  description = "ID of the Customers OU."
}

output "account_ids" {
  value       = module.aws_org.account_ids
  description = "AWS account IDs keyed by the account identifiers in the input map."
}

output "cloudflare_account_id" {
  value       = module.cloudflare_org.account_id
  description = "Cloudflare account ID used by the organization and on-premises configuration."
}
