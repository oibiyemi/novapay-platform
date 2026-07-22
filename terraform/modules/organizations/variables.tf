
# ------------------------------
# Nested OU Name Variable Block
# ------------------------------
variable "organizational_unit_name"{
  description = "List of Top_level organizational units to provision."
  type = list(string)

  validation {
    condition = alltrue([for name in  var.organizational_unit_name : 
                contains(["sandbox", "security", "workloads"], name)
    ])
    error_message = "Invalid OU name. Allowed values are: sandbox, security, workloads, non-production, production."
  }
}

# ------------------------------
# Nested OU Name Variable Block
# ------------------------------
variable "nested_ou_name"{
  description = "Nested OUs under workloads OU."
  type = list(string)

  validation {
    condition = alltrue([for name in  var.nested_ou_name : 
                contains(["non-production", "production"], name)
    ])
    error_message = "Invalid OU name. Allowed values are: non-production, production."
  }
}

# ---------------------------------
# Map Variables For MEMBER ACCOUNTS
# ---------------------------------
variable "account_configs" {

  description = "AWS accounts to create in the organization"
  type = map(object({
        email = string
        ou = string
}))
  
  validation {
    condition = alltrue([for name in keys(var.account_configs): 
    startswith(name, "novapay-") && can(regex("^[a-z0-9-]*$",name))])
    error_message = "Account names must start with 'novapay-' and contain only lowercase letters, numbers, and hyphens."
  }
}

