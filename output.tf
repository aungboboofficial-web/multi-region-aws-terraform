################################################################################
# VPCs
################################################################################

output "all_vpcs" {
  description = "Every VPC with its region, ID and CIDR"
  value = {
    customer_profile = {
      region = local.singapore_region
      id     = module.customer_profile_vpc.vpc_id
      cidr   = module.customer_profile_vpc.vpc_cidr_block
    }
    account = {
      region = local.tokyo_region
      id     = module.account_vpc.vpc_id
      cidr   = module.account_vpc.vpc_cidr_block
    }
    statement = {
      region = local.ireland_region
      id     = module.statement_vpc.vpc_id
      cidr   = module.statement_vpc.vpc_cidr_block
    }
  }
}

output "customer_profile_vpc_id" {
  description = "ID of the customer profile VPC (also hosts the bastion)"
  value       = module.customer_profile_vpc.vpc_id
}

output "account_vpc_id" {
  description = "ID of the account VPC"
  value       = module.account_vpc.vpc_id
}

output "statement_vpc_id" {
  description = "ID of the statement VPC"
  value       = module.statement_vpc.vpc_id
}

################################################################################
# Bastion access
################################################################################

output "bastion_public_ip" {
  description = "Elastic IP of the bastion host - SSH here"
  value       = aws_eip.bastion.public_ip
}

output "ssh_command" {
  description = "Ready-to-paste SSH command, once the key is extracted"
  value       = "ssh -i bastion.pem ec2-user@${aws_eip.bastion.public_ip}"
}

################################################################################
# Instance private IPs - targets for hopping from the bastion
################################################################################

output "instance_private_ips" {
  description = "Private IP of each application instance"
  value = {
    customer_profile = module.customer_profile_ec2_instance.private_ip
    account          = module.account_ec2_instance.private_ip
    statement        = module.statement_ec2_instance.private_ip
  }
}

################################################################################
# Load balancers
################################################################################

output "alb_dns_names" {
  description = "AWS-assigned DNS name of each ALB"
  value = {
    customer_profile = module.customer_profile_alb.dns_name
    account          = module.account_alb.dns_name
    statement        = module.statement_alb.dns_name
  }
}

################################################################################
# DNS
################################################################################



output "public_zone_name_servers" {
  description = "Name servers for the public zone. Point your registrar at these."
  value       = var.create_public_zone ? aws_route53_zone.public[0].name_servers : []
}

output "private_zone_id" {
  description = "ID of the private hosted zone"
  value       = aws_route53_zone.private.zone_id
}

################################################################################
# Outputs
################################################################################

output "sg_to_tokyo_peering_id" {
  description = "Peering connection ID: Singapore customer_profile <-> Tokyo account"
  value       = aws_vpc_peering_connection.sg_to_tokyo.id
}

output "tokyo_to_ireland_peering_id" {
  description = "Peering connection ID: Tokyo account <-> Ireland statement"
  value       = aws_vpc_peering_connection.tokyo_to_ireland.id
}


################################################################################
# Private keys - sensitive
#
#   terraform output -raw bastion_private_key          > bastion.pem
#   terraform output -raw customer_profile_private_key > customer-profile.pem
#   terraform output -raw account_private_key          > account.pem
#   terraform output -raw statement_private_key        > statement.pem
#   chmod 400 *.pem
################################################################################

output "bastion_private_key" {
  description = "Private key for SSH access to the bastion"
  value       = tls_private_key.bastion.private_key_openssh
  sensitive   = true
}

output "customer_profile_private_key" {
  description = "Private key for SSH access to customer profile instances"
  value       = tls_private_key.customer_profile.private_key_openssh
  sensitive   = true
}

output "account_private_key" {
  description = "Private key for SSH access to account instances"
  value       = tls_private_key.account.private_key_openssh
  sensitive   = true
}

output "statement_private_key" {
  description = "Private key for SSH access to statement instances"
  value       = tls_private_key.statement.private_key_openssh
  sensitive   = true
}

output "dns_names" {
  value = {
    customer_profile = aws_route53_record.cp.fqdn      # was cp_public
    account          = aws_route53_record.ac.fqdn
    statement        = aws_route53_record.st.fqdn
  }
}