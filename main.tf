################################################################################
# Customer Profile VPC (Singapore)
#
#   2 PUBLIC  subnets - bastion host + internet-facing ALB
#   2 PRIVATE subnets - application EC2 instances
#
# The bastion now lives in this VPC, so reaching the app instances needs no
# peering at all - they are on the same network. Security groups can also
# reference each other directly, which only works within a region.
################################################################################
module "customer_profile_vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.8.0"

  providers = {
    aws = aws.singapore
  }

  name = var.customer_profile_vpc_name
  cidr = var.customer_profile_vpc_cidr
  azs  = var.customer_profile_vpc_azs

  public_subnets  = var.customer_profile_vpc_public_subnets
  private_subnets = var.customer_profile_vpc_private_subnets
  manage_default_security_group = false
  # Gives the bastion in a public subnet an auto-assigned public IP
  map_public_ip_on_launch = true

  tags = var.tags
}

################################################################################
# Account VPC (Tokyo) - 2 PRIVATE subnets
################################################################################
module "account_vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.8.0"

  providers = {
    aws = aws.tokyo
  }

  name = var.account_vpc_name
  cidr = var.account_vpc_cidr
  azs  = var.account_vpc_azs
  manage_default_security_group = false
  private_subnets = var.account_vpc_private_subnets

  tags = var.tags
}

################################################################################
# Statement VPC (Ireland) - 2 PRIVATE subnets
################################################################################
module "statement_vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.8.0"

  providers = {
    aws = aws.ireland
  }

  name = var.statement_vpc_name
  cidr = var.statement_vpc_cidr
  azs  = var.statement_vpc_azs
  manage_default_security_group = false
  private_subnets = var.statement_vpc_private_subnets

  tags = var.tags
}