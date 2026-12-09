resource "aws_organizations_organizational_unit" "customer" {
  for_each = var.customer_ous

  name      = each.value
  parent_id = aws_organizations_organizational_unit.customers.id
}

locals {
  built_in_ou_ids = {
    customers          = aws_organizations_organizational_unit.customers.id
    workloads          = aws_organizations_organizational_unit.workloads.id
    workloads_external = aws_organizations_organizational_unit.workloads_external.id
    workloads_internal = aws_organizations_organizational_unit.workloads_internal.id
  }

  customer_ou_ids = {
    for key, ou in aws_organizations_organizational_unit.customer : key => ou.id
  }

  parent_ou_ids = merge(local.built_in_ou_ids, local.customer_ou_ids)
}

resource "aws_organizations_account" "member" {
  for_each = var.accounts

  name      = each.value.name
  email     = each.value.email
  parent_id = local.parent_ou_ids[each.value.parent_ou]
}

moved {
  from = aws_organizations_organizational_unit.customers_julmosport
  to   = aws_organizations_organizational_unit.customer["julmosport"]
}

moved {
  from = aws_organizations_account.julmosport_web_prod
  to   = aws_organizations_account.member["julmosport_web_prod"]
}
