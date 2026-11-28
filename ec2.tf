################################################################################
# EC2 instances
#
# AMI IDs are REGION-SPECIFIC, so each region needs its own lookup. A data
# source inherits no provider automatically in a multi-region config - the
# `provider` line is required.
################################################################################

data "aws_ami" "al2023_singapore" {
  provider    = aws.singapore
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

data "aws_ami" "al2023_tokyo" {
  provider    = aws.tokyo
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

data "aws_ami" "al2023_ireland" {
  provider    = aws.ireland
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

################################################################################
# Bastion - PUBLIC subnet of the customer_profile VPC
################################################################################
module "bastion_ec2_instance" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  version = "~> 6.1"

  providers = {
    aws = aws.singapore
  }

  name = "bastion"

  instance_type = var.instance_type
  ami           = data.aws_ami.al2023_singapore.id
  key_name      = aws_key_pair.bastion.key_name

  subnet_id              = module.customer_profile_vpc.public_subnets[0]
  vpc_security_group_ids = [module.bastion_security_group.id]
  create_security_group  = false

  associate_public_ip_address = true

  tags = merge(var.tags, {
    Name = "bastion"
    Role = "jump-host"
  })
}

# Static IP so it survives stop/start
resource "aws_eip" "bastion" {
  provider = aws.singapore
  domain   = "vpc"

  instance = module.bastion_ec2_instance.id

  tags = merge(var.tags, {
    Name = "bastion-eip"
  })
}

################################################################################
# Customer Profile app - PRIVATE subnet of the same VPC
################################################################################
module "customer_profile_ec2_instance" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  version = "~> 6.1"

  providers = {
    aws = aws.singapore
  }

  name = "customer-profile"

  instance_type = var.instance_type
  ami           = data.aws_ami.al2023_singapore.id
  key_name      = aws_key_pair.customer_profile.key_name

  subnet_id              = module.customer_profile_vpc.private_subnets[0]
  create_security_group  = false
  vpc_security_group_ids = [module.customer_profile_security_group.id]

  tags = merge(var.tags, {
    Name = "customer-profile"
    Role = "app"
  })
}

################################################################################
# Account app (Tokyo)
################################################################################
module "account_ec2_instance" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  version = "~> 6.1"

  providers = {
    aws = aws.tokyo
  }

  name = "account"

  instance_type = var.instance_type
  ami           = data.aws_ami.al2023_tokyo.id
  key_name      = aws_key_pair.account.key_name

  subnet_id              = module.account_vpc.private_subnets[0]
  create_security_group  = false
  vpc_security_group_ids = [module.account_security_group.id]

  tags = merge(var.tags, {
    Name = "account"
    Role = "app"
  })
}

################################################################################
# Statement app (Ireland)
################################################################################
module "statement_ec2_instance" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  version = "~> 6.1"

  providers = {
    aws = aws.ireland
  }

  name = "statement"

  instance_type = var.instance_type
  ami           = data.aws_ami.al2023_ireland.id
  key_name      = aws_key_pair.statement.key_name

  subnet_id              = module.statement_vpc.private_subnets[0]
  create_security_group  = false
  vpc_security_group_ids = [module.statement_security_group.id]

  tags = merge(var.tags, {
    Name = "statement"
    Role = "app"
  })
}
