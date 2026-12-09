# --------------------------------------------- #
# --------------- AWS + OpenTofu -------------- #
# --------------------------------------------- #
aws_account_id = "543634431649"
aws_region = "eu-west-1"
otf_state_s3_bucket_name = "spacetimewave-awsorg-otf-prod-euwest1-s3"
otf_state_s3_file_name = "spacetimewave/aws/org/terraform.tfstate"
github_repository = "spacetimewave/spacetimewave-awsorg"
github_repository_with_id = "repo:spacetimewave@149199867/spacetimewave-awsorg@1261335819"
github_repository_branch = "main"

# --------------------------------------------- #
# ------------------ Project ------------------ #
# --------------------------------------------- #
root_account_email = "javier.hernandezsanchez@outlook.com"
aws_org_customer_ous = {
  julmosport = "julmosport"
}

aws_org_accounts = {
  julmosport_web_prod = {
    name      = "julmosport-web-prod"
    email     = "javier.hernandezsanchez+julmosport@outlook.com"
    parent_ou = "julmosport"
  }
}
