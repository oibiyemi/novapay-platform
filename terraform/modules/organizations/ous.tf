
# -----------------------------------------
# TOP AND NESTED ORGANIZATIONAL UNITS
# -----------------------------------------

# Top-level OUs (security, sandbox, workloads)
resource "aws_organizations_organizational_unit" "top_level" {
  for_each = toset(var.organizational_unit_name)
  name      = each.value
  parent_id = aws_organizations_organization.org.roots[0].id
}


# Nested OUs under Workloads (Prod and Non-Prod)
resource "aws_organizations_organizational_unit" "workloads_nested" {
  for_each = toset(var.nested_ou_name)
  name      = each.value
  parent_id = aws_organizations_organizational_unit.top_level["workloads"].id
}
