# -------------------
# Organization ID
# -------------------
output "organization_id" {
  value = aws_organizations_organization.org.id
}


# -------------------
# Root ID
# -------------------

output "root_id" {
  value = aws_organizations_organization.org.roots[0].id
}


# ----------------------
# Organization Units ID
# ----------------------
output "ou_ids" {
  # Why merge()? It combines both loops into one map
  value = merge(
    { for name in var.organizational_unit_name : name => aws_organizations_organizational_unit.top_level[name].id },
    { for name in var.nested_ou_name : name => aws_organizations_organizational_unit.workloads_nested[name].id }
  )
}


# -----------------------------------------------------------------------------
# OUTPUT: Consolidated Member Account Metadata Map
# -----------------------------------------------------------------------------
# Purpose: Exposes a structured dictionary of all provisioned AWS accounts 
# mapped by their internal key name. 
# 
# Why it matters: This allows the root module or downstream environments 
# to dynamically reference Account IDs, ARNs, and parent OUs without 
# hardcoding values across the codebase.
# -----------------------------------------------------------------------------
output "account_ids" {
  value = { for name, config in var.account_configs : 
    name => { 
      id    = aws_organizations_account.accounts[name].id
      arn   = aws_organizations_account.accounts[name].arn
      email = aws_organizations_account.accounts[name].email
      ou    = aws_organizations_account.accounts[name].parent_id
    }
  }
}