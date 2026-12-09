module "aws_org" {
  source = "./modules/aws-org"

  customer_ous = var.aws_org_customer_ous
  accounts     = var.aws_org_accounts
}

