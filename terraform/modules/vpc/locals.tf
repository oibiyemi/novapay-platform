# =====================
# LOCAL VALUES
# =====================


locals {

  common_tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "Terraform"
  }

  newbits = 4

  public = [
    cidrsubnet(var.vpc_cidr, local.newbits, 0),
    cidrsubnet(var.vpc_cidr, local.newbits, 1)
  ]

  private = [
    cidrsubnet(var.vpc_cidr, local.newbits, 2),
    cidrsubnet(var.vpc_cidr, local.newbits, 3)
  ]

  # slice(list, start, end[exclusive])
  azs = slice(data.aws_availability_zones.available.names, 0, 2)

  # Route Tables - Public and private
  route_table_tiers = toset(["public", "private"])

  routes = {
    public = {
      destination_cidr_block = "0.0.0.0/0"
      gateway_key = "igw"
    }
    private = {
      destination_cidr_block = "0.0.0.0/0"
      gateway_key = "nat"
    }
  }

  # -------------
  # Subnet Map
  # -------------

  subnet_configs = {
    public_subnet_1  = { availability_zone = local.azs[0], cidr = local.public[0] }
    public_subnet_2  = { availability_zone = local.azs[1], cidr = local.public[1] }
    private_subnet_1 = { availability_zone = local.azs[0], cidr = local.private[0] }
    private_subnet_2 = { availability_zone = local.azs[1], cidr = local.private[1] }
  }

}