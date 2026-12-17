variable "customer_ous" {
  description = "Customer organizational units to create, keyed by a stable identifier."
  type        = map(string)
}

variable "accounts" {
  description = "AWS member accounts to create, keyed by a stable identifier."
  type = map(object({
    name      = string
    email     = string
    parent_ou = string
  }))
}
