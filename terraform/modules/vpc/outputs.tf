# ================================
# VPC - OUTPUT BLOCKS 
# ================================

# output "vpc_id" {
#   description = "The ID of the VPC"
#   value       = aws_vpc.novapay_vpc.id
# }


# # Public Subnet IDs
# output "public_subnet_ids" {
#   description = "The ID of the public subnets"
#   value = [ for k,v  in aws_subnet.novapay_subnet :  ]
# }

# # Private Subnets IDs
# output "private_subnet_ids" {
#   description = "The ID of the private subnets"
#   value = [ ]
# }


# TEMPORARY - delete after you've inspected
output "_debug_subnet_map" {
  value = aws_subnet.novapay_subnet
}

output "_debug_subnet_configs" {
  value = local.subnet_configs
}