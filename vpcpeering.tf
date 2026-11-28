################################################################################
# VPC Peering
#
#   Singapore (customer_profile_vpc)  <-->  Tokyo   (account_vpc)
#   Tokyo     (account_vpc)           <-->  Ireland (statement_vpc)
#
# NOTE: VPC peering is NOT transitive. Singapore cannot reach Ireland through
# Tokyo. If you need that path, add a third peering connection (or move to
# Transit Gateway with peered attachments).
################################################################################

locals {
  singapore_region = "ap-southeast-1"
  tokyo_region     = "ap-northeast-1"
  ireland_region   = "eu-west-1"
}

################################################################################
# Singapore (customer_profile) <--> Tokyo (account)
################################################################################

# Requester side - created in Singapore
resource "aws_vpc_peering_connection" "sg_to_tokyo" {
  provider = aws.singapore

  vpc_id      = module.customer_profile_vpc.vpc_id
  peer_vpc_id = module.account_vpc.vpc_id
  peer_region = local.tokyo_region

  # Cross-region peering cannot auto-accept on the requester side.
  auto_accept = false

  tags = {
    Name      = "${var.customer_profile_vpc_name}-to-${var.account_vpc_name}"
    Terraform = "true"
  }
}

# Accepter side - approved in Tokyo
resource "aws_vpc_peering_connection_accepter" "sg_to_tokyo" {
  provider = aws.tokyo

  vpc_peering_connection_id = aws_vpc_peering_connection.sg_to_tokyo.id
  auto_accept               = true

  tags = {
    Name      = "${var.customer_profile_vpc_name}-to-${var.account_vpc_name}-accepter"
    Terraform = "true"
  }
}

# Let each side resolve the other's private DNS names to private IPs
resource "aws_vpc_peering_connection_options" "sg_to_tokyo_requester" {
  provider = aws.singapore

  vpc_peering_connection_id = aws_vpc_peering_connection_accepter.sg_to_tokyo.id

  requester {
    allow_remote_vpc_dns_resolution = true
  }
}

resource "aws_vpc_peering_connection_options" "sg_to_tokyo_accepter" {
  provider = aws.tokyo

  vpc_peering_connection_id = aws_vpc_peering_connection_accepter.sg_to_tokyo.id

  accepter {
    allow_remote_vpc_dns_resolution = true
  }
}

# Routes: Singapore -> Tokyo
resource "aws_route" "sg_to_tokyo" {
  provider = aws.singapore
  count    = length(var.customer_profile_vpc_azs)

  route_table_id            = module.customer_profile_vpc.private_route_table_ids[count.index]
  destination_cidr_block    = var.account_vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.sg_to_tokyo.id

  depends_on = [aws_vpc_peering_connection_accepter.sg_to_tokyo]
}

# Routes: Tokyo -> Singapore
resource "aws_route" "tokyo_to_sg" {
  provider = aws.tokyo
  count    = length(var.account_vpc_azs)

  route_table_id            = module.account_vpc.private_route_table_ids[count.index]
  destination_cidr_block    = var.customer_profile_vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.sg_to_tokyo.id

  depends_on = [aws_vpc_peering_connection_accepter.sg_to_tokyo]
}

################################################################################
# Tokyo (account) <--> Ireland (statement)
################################################################################

# Requester side - created in Tokyo
resource "aws_vpc_peering_connection" "tokyo_to_ireland" {
  provider = aws.tokyo

  vpc_id      = module.account_vpc.vpc_id
  peer_vpc_id = module.statement_vpc.vpc_id
  peer_region = local.ireland_region

  auto_accept = false

  tags = {
    Name      = "${var.account_vpc_name}-to-${var.statement_vpc_name}"
    Terraform = "true"
  }
}

# Accepter side - approved in Ireland
resource "aws_vpc_peering_connection_accepter" "tokyo_to_ireland" {
  provider = aws.ireland

  vpc_peering_connection_id = aws_vpc_peering_connection.tokyo_to_ireland.id
  auto_accept               = true

  tags = {
    Name      = "${var.account_vpc_name}-to-${var.statement_vpc_name}-accepter"
    Terraform = "true"
  }
}

resource "aws_vpc_peering_connection_options" "tokyo_to_ireland_requester" {
  provider = aws.tokyo

  vpc_peering_connection_id = aws_vpc_peering_connection_accepter.tokyo_to_ireland.id

  requester {
    allow_remote_vpc_dns_resolution = true
  }
}

resource "aws_vpc_peering_connection_options" "tokyo_to_ireland_accepter" {
  provider = aws.ireland

  vpc_peering_connection_id = aws_vpc_peering_connection_accepter.tokyo_to_ireland.id

  accepter {
    allow_remote_vpc_dns_resolution = true
  }
}

# Routes: Tokyo -> Ireland
resource "aws_route" "tokyo_to_ireland" {
  provider = aws.tokyo
  count    = length(var.account_vpc_azs)

  route_table_id            = module.account_vpc.private_route_table_ids[count.index]
  destination_cidr_block    = var.statement_vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.tokyo_to_ireland.id

  depends_on = [aws_vpc_peering_connection_accepter.tokyo_to_ireland]
}

# Routes: Ireland -> Tokyo
resource "aws_route" "ireland_to_tokyo" {
  provider = aws.ireland
  count    = length(var.statement_vpc_azs)

  route_table_id            = module.statement_vpc.private_route_table_ids[count.index]
  destination_cidr_block    = var.account_vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.tokyo_to_ireland.id

  depends_on = [aws_vpc_peering_connection_accepter.tokyo_to_ireland]
}

