# ================================================================================
# Data source to fetch all available AWS availability zones in the current region 
# ================================================================================
data "aws_availability_zones" "available" {
  state = "available"
}

# data.aws_availability_zones.available = {
#   group_names = [
#     "ca-central-1"
#   ]

#   id = "ca-central-1"

#   names = [
#     "ca-central-1a",
#     "ca-central-1b",
#     "ca-central-1d"
#   ]

#   zone_ids = [
#     "cac1-az1",
#     "cac1-az2",
#     "cac1-az3"
#   ]

#   state = "available"
# }