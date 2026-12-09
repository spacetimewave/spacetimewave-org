module "aws_org" {
  source = "./modules/aws-org"

  customer_ous = var.aws_org_customer_ous
  accounts     = var.aws_org_accounts
}

# Keep the existing root-module state addresses when the organization
# resources move into the child module.
moved {
  from = aws_organizations_organization.this
  to   = module.aws_org.aws_organizations_organization.this
}

moved {
  from = aws_organizations_organizational_unit.workloads
  to   = module.aws_org.aws_organizations_organizational_unit.workloads
}

moved {
  from = aws_organizations_organizational_unit.workloads_external
  to   = module.aws_org.aws_organizations_organizational_unit.workloads_external
}

moved {
  from = aws_organizations_organizational_unit.workloads_internal
  to   = module.aws_org.aws_organizations_organizational_unit.workloads_internal
}

moved {
  from = aws_organizations_organizational_unit.customers
  to   = module.aws_org.aws_organizations_organizational_unit.customers
}

moved {
  from = aws_organizations_organizational_unit.customers_julmosport
  to   = module.aws_org.aws_organizations_organizational_unit.customer["julmosport"]
}

moved {
  from = aws_organizations_account.julmosport_web_prod
  to   = module.aws_org.aws_organizations_account.member["julmosport_web_prod"]
}
