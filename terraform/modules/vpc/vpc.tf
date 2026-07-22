# =============
# VPC - NETWORK
#===============

resource "aws_vpc" "novapay_vpc" {
  cidr_block           = var.vpc_cidr
  instance_tenancy     = var.tenancy
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-${var.environment}-vpc"
  })
}



# ==============================
# SUBNETS - PUBLIC AND PRIVATE
#===============================

resource "aws_subnet" "novapay_subnet" {
  vpc_id                  = aws_vpc.novapay_vpc.id
  for_each                = local.subnet_configs
  cidr_block              = each.value.cidr
  availability_zone       = each.value.availability_zone
  map_public_ip_on_launch = startswith(each.key, "public") ? true : false


  tags = merge(local.common_tags, {
    Name = "${var.project_name}-${var.environment}-${each.key}"
  })
}


#===================
# INTERNET GATEWAY
#===================

resource "aws_internet_gateway" "novapay_igw" {
  vpc_id = aws_vpc.novapay_vpc.id

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-${var.environment}-igw"
  })
}

# ============
# NAT GATEWAY
# ============

# 1. Allocate an Elastic IP for the NAT Gateway
resource "aws_eip" "nat_eip" {
  domain = "vpc"

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-${var.environment}-eip"
  })
}

#  NAT Gateway
resource "aws_nat_gateway" "novapay_nat" {
  allocation_id = aws_eip.nat_eip.id
  subnet_id     = aws_subnet.novapay_subnet["public_subnet_1"].id # We are mapping to one public subnet

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-${var.environment}-nat"
  })

  # Recommended to ensure the IGW is created first
  depends_on = [aws_internet_gateway.novapay_igw]
}



# +++++++++++++++++++++++++++++++++++++++++++++
# ROUTE TABLE + ROUTE + ROUTE TABLE ASSOCIATION
# +++++++++++++++++++++++++++++++++++++++++++++

# ============
# ROUTE TABLE
# ============

resource "aws_route_table" "novapay_route_table" {
  for_each = local.route_table_tiers
  vpc_id   = aws_vpc.novapay_vpc.id
  tags = merge(local.common_tags, {
    Name = "${var.project_name}-${var.environment}-${each.key}-rt"
  })
}


# ======================
# ROUTES - PUB AND PRIV
# ======================
resource "aws_route" "rt" {
  for_each = local.routes
  route_table_id         = aws_route_table.novapay_route_table[each.key].id
  destination_cidr_block = each.value.destination_cidr_block
  gateway_id             = each.value.gateway_key == "igw" ? aws_internet_gateway.novapay_igw.id : null
  nat_gateway_id         = each.value.gateway_key == "nat" ? aws_nat_gateway.novapay_nat.id : null
}


# =======================================================
# ROUTE TABLE ASSOCIATION 
# create an association between a route table 
# and a subnet or a route table and an internet gateway 
# =======================================================
resource "aws_route_table_association" "novapay_rta" {
  for_each       = local.subnet_configs
  subnet_id      = aws_subnet.novapay_subnet[each.key].id
  route_table_id = startswith(each.key, "public") ? aws_route_table.novapay_route_table["public"].id : aws_route_table.novapay_route_table["private"].id
}