variable "project_name" {
  type        = string
  description = "NovaPay project name used across all resource naming."


  validation {
    condition     = can(regex("^[a-z0-9-]{3,20}$", var.project_name))
    error_message = "project_name must be lowercase, alphanumeric or hyphens, 3–20 characters."
  }
}


variable "environment" {
  type        = string
  description = "Deployment environment for NovaPay resources."


  validation {
    condition     = anytrue([for e in ["dev", "staging", "uat", "prod"] : e == var.environment])
    error_message = "Environment must be one of: dev, staging, prod, uat."
  }
}

variable "region" {
  type        = string
  description = "Region."


  validation {
    condition = contains(["ca-central-1", "ca-west-1"], var.region)

    error_message = "Region must be a supported NovaPay AWS region: ca-central-1 or ca-west-1."
  }
}



variable "vpc_cidr" {
  type        = string
  description = "Defines the IP address range for VPC."

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "CIDR must be a valid address."
  }
}



variable "tenancy" {
  description = "The tenancy for the VPC"
  type        = string
  default     = "default"
}

