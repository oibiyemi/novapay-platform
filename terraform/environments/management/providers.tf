# # =================
# # PROVIDER BLOCK
# # =================
# terraform {
#   required_version = ">= 1.2.0"

#   required_providers {
#     aws = {
#       source  = "hashicorp/aws"
#       version = "~> 5.0"
#     }
#   }



#   # =============
#   # BACKEND BLOCK
#   # =============
#   backend "s3" {
#     bucket         = "novapay-management-state-storage"
#     key            = "environments/management/terraform.tfstate"
#     region         = "ca-central-1"
#     encrypt        = true                # Highly recommended for security
#     dynamodb_table = "novapay-management-table" # Legacy locking (pre-1.10)
#   }
# }

# provider "aws" {
#   region = "ca-central-1"
# }
