novapay-platform/
├── .github/
│   └── workflows/
│       ├── terraform-ci.yml                    # existing (update tf version to ~1.10)
│       └── terraform-reusable.yml              # ★ NEW — reusable workflow (workflow_call)
│
├── terraform/
│   ├── state-bootstrap/state/                  # existing
│   │
│   ├── modules/
│   │   ├── s3/                                 # existing
│   │   ├── logging/                            # existing
│   │   ├── openidconnect/                      # existing
│   │   ├── vpc/                                # existing
│   │   │
│   │   ├── organizations/                      # ★ NEW — the org + OU hierarchy
│   │   │   ├── main.tf                         #   aws_organizations_organization
│   │   │   ├── ous.tf                          #   all OUs (security, workloads, sandbox, prod, nonprod)
│   │   │   ├── accounts.tf                     #   aws_organizations_account (payments-prod, etc.)
│   │   │   ├── variables.tf
│   │   │   ├── outputs.tf
│   │   │   └── locals.tf
│   │   │
│   │   ├── scp/                                # ★ NEW — Service Control Policies
│   │   │   ├── policies.tf                     #   aws_organizations_policy (regional restriction, etc.)
│   │   │   ├── attachments.tf                  #   aws_organizations_policy_attachment
│   │   │   ├── templates/                      #   JSON policy documents
│   │   │   │   ├── regional-restriction.json
│   │   │   │   └── deny-public-s3.json
│   │   │   ├── variables.tf
│   │   │   ├── outputs.tf
│   │   │   └── locals.tf
│   │   │
│   │   └── account-baseline/                   # ★ NEW — bootstrap config for each new account
│   │       ├── cloudtrail.tf                   #   centralized trail → log archive bucket
│   │       ├── guardduty.tf                    #   member enrollment
│   │       ├── config.tf                       #   AWS Config recorder + rules
│   │       ├── flowlogs.tf                     #   VPC flow logs → central log archive
│   │       ├── variables.tf
│   │       ├── outputs.tf
│   │       └── locals.tf
│   │
│   └── environments/
│       ├── dev/                                # existing — your current workload account
│       │   ├── main.tf
│       │   ├── variables.tf
│       │   ├── terraform.tfvars
│       │   ├── providers.tf
│       │   ├── outputs.tf
│       │   └── locals.tf
│       │
│       ├── management/                         # ★ NEW — runs in the management (root) account
│       │   ├── main.tf                         #   calls modules/organizations + modules/scp
│       │   ├── variables.tf
│       │   ├── terraform.tfvars
│       │   ├── providers.tf                    #   backend: s3 key "management/terraform.tfstate"
│       │   ├── outputs.tf
│       │   └── locals.tf
│       │
│       └── security/                           # ★ NEW — runs in the log-archive/audit account
│           ├── main.tf                         #   calls modules/logging (central log bucket)
│           ├── variables.tf
│           ├── terraform.tfvars
│           ├── providers.tf                    #   assumes role into security account
│           ├── outputs.tf
│           └── locals.tf