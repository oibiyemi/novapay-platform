module "organizations" {
  source = "../../modules/organizations"

  organizational_unit_name = var.organizational_unit_name
  nested_ou_name           = var.nested_ou_name
  account_configs          = var.account_configs
}