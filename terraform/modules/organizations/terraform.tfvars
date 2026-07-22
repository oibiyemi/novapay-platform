
organizational_unit_name = ["sandbox", "security", "workloads"]
nested_ou_name = ["non-production", "production"]
account_configs = {
  "novapay-payments-prod" = {
        email = "aws-payments-prod@novapay.com"
        ou = "production"
    }
    "novapay-sandbox-lab" = {
        email = "aws-sandbox-lab@novapay.com"
        ou = "sandbox"
    }
    "novapay-log-archive" = {
        email = "aws-log-archive@novapay.com"
        ou = "security"
    }
    "novapay-audit" = {
        email = "aws-audit@novapay.com"
        ou = "security"
    }
}
