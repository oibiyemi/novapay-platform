# -----------------------------------------
# MEMBER ACCOUNTS
# -----------------------------------------
resource "aws_organizations_account" "accounts" {
  for_each  = var.account_configs
  name      = each.key
  email     = each.value.email
  role_name = "OrganizationAccountAccessRole"
  parent_id = each.value.ou == "production" || each.value.ou == "non-production" ? aws_organizations_organizational_unit.workloads_nested[each.value.ou].id : aws_organizations_organizational_unit.top_level[each.value.ou].id

  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Environment = each.value.ou
  }
}



