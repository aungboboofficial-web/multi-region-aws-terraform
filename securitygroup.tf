################################################################################
# Security Groups
#
# Traffic flow:
#
#   internet            -> customer_alb        :80 / :443
#   customer_alb        -> customer_profile    :9001
#   customer_profile    -> account_alb         :9002   (Singapore -> Tokyo)
#   account_alb         -> account             :9002
#   account             -> statement_alb       :9003   (Tokyo -> Ireland)
#   statement_alb       -> statement           :9003
#   bastion             -> all instances       :22
#
# Security group REFERENCES only work between groups in the SAME region.
# Anything crossing a region boundary must use a CIDR block instead.
#
# Egress to each VPC's own CIDR is left wide open so instances can reach the
# VPC DNS resolver (VPC base address + 2, port 53). Without it, name lookups
# such as account.aincloud.net fail before any traffic leaves.
################################################################################

################################################################################
# BASTION SG - Singapore, customer_profile VPC, public subnet
################################################################################
module "bastion_security_group" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "6.0.0"

  providers = {
    aws = aws.singapore
  }

  name        = "bastion-sg"
  description = "Bastion host - SSH entry point"
  vpc_id      = module.customer_profile_vpc.vpc_id

  ingress_rules = {
    ssh_from_workstation = {
      from_port   = 22
      to_port     = 22
      ip_protocol = "tcp"
      cidr_ipv4   = var.bastion_ssh_allowed_cidr
      description = "SSH from my workstation"
    }
  }

  egress_rules = {
    # Needs broad egress: SSH to instances in all three regions, plus
    # internet access for package installs.
    all = {
      ip_protocol = "-1"
      cidr_ipv4   = "0.0.0.0/0"
      description = "All outbound"
    }
  }

  tags = merge(var.tags, { Name = "bastion-sg" })
}

################################################################################
# CUSTOMER ALB SG - Singapore, public, internet-facing
################################################################################
module "customer_alb_sg" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "6.0.0"

  providers = {
    aws = aws.singapore
  }

  name        = "customer-alb-sg"
  description = "Customer internet-facing ALB"
  vpc_id      = module.customer_profile_vpc.vpc_id

  ingress_rules = {
    http = {
      from_port   = 80
      to_port     = 80
      ip_protocol = "tcp"
      cidr_ipv4   = "0.0.0.0/0"
      description = "HTTP from the internet"
    }
    https = {
      from_port   = 443
      to_port     = 443
      ip_protocol = "tcp"
      cidr_ipv4   = "0.0.0.0/0"
      description = "HTTPS from the internet"
    }
  }

  egress_rules = {
    # Forwarding and health checks to the customer_profile instances.
    # Uses a CIDR rather than a security group reference: the instance SG
    # already references THIS group for ingress, and referencing it back
    # would create a dependency cycle between the two modules.
    to_customer_profile = {
      from_port   = var.customer_app_port
      to_port     = var.customer_app_port
      ip_protocol = "tcp"
      cidr_ipv4   = var.account_vpc_cidr
      description = "Forward and health check to customer_profile:9001"
    }
  }

  tags = merge(var.tags, { Name = "customer-alb-sg" })
}

################################################################################
# CUSTOMER_PROFILE INSTANCE SG - Singapore, private subnet
################################################################################
module "customer_profile_security_group" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "6.0.0"

  providers = {
    aws = aws.singapore
  }

  name        = "customer-profile-sg"
  description = "Customer profile application instances"
  vpc_id      = module.customer_profile_vpc.vpc_id

  ingress_rules = {
    ssh_from_bastion = {
      from_port                    = 22
      to_port                      = 22
      ip_protocol                  = "tcp"
      referenced_security_group_id = module.bastion_security_group.id
      description                  = "SSH from the bastion"
    }
    app_from_alb = {
      from_port                    = var.customer_app_port
      to_port                      = var.customer_app_port
      ip_protocol                  = "tcp"
      referenced_security_group_id = module.customer_alb_sg.id
      description                  = "Port 9001 from the customer ALB"
    }
  }

  egress_rules = {
    # VPC DNS resolver lives at 10.0.0.2 - without this, name lookups fail
    within_vpc = {
      ip_protocol = "-1"
      cidr_ipv4   = var.customer_profile_vpc_cidr
      description = "All traffic within this VPC, including the DNS resolver"
    }
    # Cross-region to the account ALB in Tokyo - CIDR, not an SG reference
    to_account_alb = {
      from_port   = var.account_app_port
      to_port     = var.account_app_port
      ip_protocol = "tcp"
      cidr_ipv4   = var.account_vpc_cidr
      description = "Upstream call to account ALB:9002 in Tokyo"
    }
  }

  tags = merge(var.tags, { Name = "customer-profile-sg" })
}

################################################################################
# ACCOUNT ALB SG - Tokyo, internal
################################################################################
module "account_alb_sg" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "6.0.0"

  providers = {
    aws = aws.tokyo
  }

  name        = "account-alb-sg"
  description = "Account internal ALB"
  vpc_id      = module.account_vpc.vpc_id

  ingress_rules = {
    # From Singapore over the peering - cross-region, so CIDR
    from_customer_profile = {
      from_port   = var.account_app_port
      to_port     = var.account_app_port
      ip_protocol = "tcp"
      cidr_ipv4   = var.customer_profile_vpc_cidr
      description = "Port 9002 from the Singapore VPC"
    }
    # From inside Tokyo, useful for testing directly on the instance
    from_own_vpc = {
      from_port   = var.account_app_port
      to_port     = var.account_app_port
      ip_protocol = "tcp"
      cidr_ipv4   = var.account_vpc_cidr
      description = "Port 9002 from within the account VPC"
    }
  }

  egress_rules = {
    # VPC DNS resolver lives at 10.0.0.2 - without this, name lookups fail
    within_vpc = {
      ip_protocol = "-1"
      cidr_ipv4   = var.customer_profile_vpc_cidr
      description = "All traffic within this VPC, including the DNS resolver"
    }
    # Cross-region to the account ALB in Tokyo - CIDR, not an SG reference
    to_account_alb = {
      from_port   = var.account_app_port
      to_port     = var.account_app_port
      ip_protocol = "tcp"
      cidr_ipv4   = var.account_vpc_cidr
      description = "Upstream call to account ALB:9002 in Tokyo"
    }
  }
}
################################################################################
# ACCOUNT INSTANCE SG - Tokyo, private subnet
################################################################################
module "account_security_group" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "6.0.0"

  providers = {
    aws = aws.tokyo
  }

  name        = "account-sg"
  description = "Account application instances"
  vpc_id      = module.account_vpc.vpc_id

  ingress_rules = {
    # The bastion is in Singapore - cross-region, so CIDR
    ssh_from_bastion = {
      from_port   = 22
      to_port     = 22
      ip_protocol = "tcp"
      cidr_ipv4   = var.customer_profile_vpc_cidr
      description = "SSH from the bastion in Singapore"
    }
    app_from_alb = {
      from_port                    = var.account_app_port
      to_port                      = var.account_app_port
      ip_protocol                  = "tcp"
      referenced_security_group_id = module.account_alb_sg.id
      description                  = "Port 9002 from the account ALB"
    }
  }

  egress_rules = {
    within_vpc = {
      ip_protocol = "-1"
      cidr_ipv4   = var.account_vpc_cidr
      description = "All traffic within this VPC, including the DNS resolver"
    }
    to_statement_alb = {
      from_port   = var.statement_app_port
      to_port     = var.statement_app_port
      ip_protocol = "tcp"
      cidr_ipv4   = var.statement_vpc_cidr
      description = "Upstream call to statement ALB:9003 in Ireland"
    }
  }

  tags = merge(var.tags, { Name = "account-sg" })
}

################################################################################
# STATEMENT ALB SG - Ireland, internal
################################################################################
module "statement_alb_sg" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "6.0.0"

  providers = {
    aws = aws.ireland
  }

  name        = "statement-alb-sg"
  description = "Statement internal ALB"
  vpc_id      = module.statement_vpc.vpc_id

  ingress_rules = {
    from_account = {
      from_port   = var.statement_app_port
      to_port     = var.statement_app_port
      ip_protocol = "tcp"
      cidr_ipv4   = var.account_vpc_cidr
      description = "Port 9003 from the Tokyo VPC"
    }
    from_own_vpc = {
      from_port   = var.statement_app_port
      to_port     = var.statement_app_port
      ip_protocol = "tcp"
      cidr_ipv4   = var.statement_vpc_cidr
      description = "Port 9003 from within the statement VPC"
    }
  }

  egress_rules = {
    # CIDR rather than an SG reference, to avoid a dependency cycle
    to_statement = {
      from_port   = var.statement_app_port
      to_port     = var.statement_app_port
      ip_protocol = "tcp"
      cidr_ipv4   = var.statement_vpc_cidr
      description = "Forward and health check to statement:9003"
    }
  }

  tags = merge(var.tags, { Name = "statement-alb-sg" })
}

################################################################################
# STATEMENT INSTANCE SG - Ireland, private subnet
################################################################################
module "statement_security_group" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "6.0.0"

  providers = {
    aws = aws.ireland
  }

  name        = "statement-sg"
  description = "Statement application instances"
  vpc_id      = module.statement_vpc.vpc_id

  ingress_rules = {
    # Only works if customer_profile <-> statement is peered directly.
    # Peering is not transitive, so Singapore cannot reach Ireland via Tokyo.
    ssh_from_bastion = {
      from_port   = 22
      to_port     = 22
      ip_protocol = "tcp"
      cidr_ipv4   = var.customer_profile_vpc_cidr
      description = "SSH from the bastion in Singapore (needs a direct peering leg)"
    }
    # Fallback path: hop via the account instance in Tokyo
    ssh_from_account = {
      from_port   = 22
      to_port     = 22
      ip_protocol = "tcp"
      cidr_ipv4   = var.account_vpc_cidr
      description = "SSH hopped through the account instance in Tokyo"
    }
    app_from_alb = {
      from_port                    = var.statement_app_port
      to_port                      = var.statement_app_port
      ip_protocol                  = "tcp"
      referenced_security_group_id = module.statement_alb_sg.id
      description                  = "Port 9003 from the statement ALB"
    }
  }

  egress_rules = {
    # Statement is the end of the chain - no upstream calls
    within_vpc = {
      ip_protocol = "-1"
      cidr_ipv4   = var.statement_vpc_cidr
      description = "All traffic within this VPC, including the DNS resolver"
    }
  }

  tags = merge(var.tags, { Name = "statement-sg" })
}