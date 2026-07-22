variable "project_name" {
  type    = string
  default = "novapay"
}

variable "environment" {
  type    = string
  default = "dev"
}

variable "region" {
  type    = string
  default = "ca-central-1"
}

variable "enable_versioning" {
  description = "Enable versioning on the S3 bucket"
  type        = string
  default     = "Enabled"
}

variable "force_destroy" {
  type    = bool
  default = true
}


variable "repo_name" {
  type        = string
  description = "Repository name."
}


variable "github_username" {
  type        = string
  description = "Github User."
}


variable "vpc_cidr" {
  type        = string
  description = "Defines the IP address range for VPC."
}


variable "tenancy" {
  description = "The tenancy for the VPC"
  type        = string
  default     = "default"
}

