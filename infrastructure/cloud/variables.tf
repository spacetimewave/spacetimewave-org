# --------------------------------------------- #
# --------------- OpenTofu + AWS -------------- #
# --------------------------------------------- #
variable "aws_account_id" {}

variable "aws_region" {
  default = "eu-west-1"
}

variable "otf_state_s3_bucket_name" {}

variable "otf_state_s3_file_name" {}

variable "github_repository" {
  description = "GitHub repository allowed to assume the OIDC pipeline role."
}

variable "github_repository_with_id" {
  description = "GitHub repository immutable subject claim prefix for OIDC. Check repository settings > Actions > OIDC: \"org@org_id/repo@repo_id\"."
}

variable "github_repository_branch" {}

# --------------------------------------------- #
# ------------------ AWS Org ------------------ #
# --------------------------------------------- #
variable "root_account_email" {
  description = "Root-user email for the root AWS account. Must be globally unique across all AWS accounts."
}

variable "aws_org_customer_ous" {
  description = "Customer organizational units to create, keyed by a stable identifier."
  type        = map(string)
}

variable "aws_org_accounts" {
  description = "AWS member accounts to create, keyed by a stable identifier. Each parent_ou must match a customer OU key or a built-in OU key."
  type = map(object({
    name      = string
    email     = string
    parent_ou = string
  }))
}

# --------------------------------------------- #
# -------------- Cloudflare Org --------------- #
# --------------------------------------------- #
variable "cloudflare_account_id" {
  description = "Cloudflare account ID used by the organization module."
  type        = string
}

variable "cloudflare_api_token" {
  description = "Cloudflare API token for managing the configured account. Supply through a secure variable source."
  type        = string
  sensitive   = true
}

variable "cloudflare_tunnel_secret" {
  description = "Secret used to create the on-premises Cloudflare Tunnel. Supply through a secure variable source."
  type        = string
  sensitive   = true
}

variable "cloudflare_tunnel_name" {
  description = "Name of the Cloudflare Tunnel."
  type        = string
}

variable "cloudflare_tunnel_ingress_rules" {
  description = "Cloudflare Tunnel hostname and service routes."
  type = list(object({
    hostname         = string
    service          = string
    service_token_id = optional(string)
    no_tls_verify    = optional(bool, false)
  }))
}

variable "cloudflare_zone_name" {
  description = "Cloudflare zone name containing the DNS records to manage."
  type        = string
}

variable "cloudflare_cnames" {
  description = "CNAME records to manage in the Cloudflare zone."
  type = list(object({
    name    = string
    content = string
    proxied = optional(bool, false)
    ttl     = optional(number, 1)
  }))
}

variable "cloudflare_txt_records" {
  description = "TXT records to manage in the Cloudflare zone."
  type = list(object({
    name    = string
    content = string
    ttl     = optional(number, 1)
  }))
}
