################################################################################
# Common
################################################################################

variable "tags" {
  description = "Tags applied to all resources"
  type        = map(string)
  default = {
    Terraform = "true"
    Project   = "pov-demo"
  }
}

################################################################################
# Customer Profile VPC (Singapore) - hosts the bastion too
################################################################################

variable "customer_profile_vpc_name" {
  description = "Name of the customer profile VPC"
  type        = string
  default     = "customer-profile-vpc"
}

variable "customer_profile_vpc_cidr" {
  description = "CIDR block for the customer profile VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "customer_profile_vpc_azs" {
  description = "Availability zones - at least 2, required by the ALB"
  type        = list(string)
  default     = ["ap-southeast-1a", "ap-southeast-1b"]
}

variable "customer_profile_vpc_public_subnets" {
  description = "Public subnets - bastion host and internet-facing ALB"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "customer_profile_vpc_private_subnets" {
  description = "Private subnets - application instances"
  type        = list(string)
  default     = ["10.0.101.0/24", "10.0.102.0/24"]
}

################################################################################
# Account VPC (Tokyo)
################################################################################

variable "account_vpc_name" {
  description = "Name of the account VPC"
  type        = string
  default     = "account-vpc"
}

variable "account_vpc_cidr" {
  description = "CIDR block for the account VPC"
  type        = string
  default     = "172.16.0.0/16"
}

variable "account_vpc_azs" {
  description = "Availability zones - note ap-northeast-1b does not exist for most accounts"
  type        = list(string)
  default     = ["ap-northeast-1a", "ap-northeast-1c"]
}

variable "account_vpc_private_subnets" {
  description = "Private subnets for the account VPC"
  type        = list(string)
  default     = ["172.16.1.0/24", "172.16.2.0/24"]
}

################################################################################
# Statement VPC (Ireland)
################################################################################

variable "statement_vpc_name" {
  description = "Name of the statement VPC"
  type        = string
  default     = "statement-vpc"
}

variable "statement_vpc_cidr" {
  description = "CIDR block for the statement VPC. Must stay inside RFC 1918 (172.16.0.0/12 ends at 172.31.x)"
  type        = string
  default     = "172.17.0.0/16"
}

variable "statement_vpc_azs" {
  description = "Availability zones for the statement VPC"
  type        = list(string)
  default     = ["eu-west-1a", "eu-west-1b"]
}

variable "statement_vpc_private_subnets" {
  description = "Private subnets for the statement VPC"
  type        = list(string)
  default     = ["172.17.1.0/24", "172.17.2.0/24"]
}

################################################################################
# EC2
################################################################################

variable "instance_type" {
  description = "Instance type for all EC2 instances"
  type        = string
  default     = "t3.micro"
}

variable "bastion_ssh_allowed_cidr" {
  description = "Your public IP in CIDR form, e.g. 203.0.113.45/32. Find it with: curl -s ifconfig.me"
  type        = string
}

################################################################################
# DNS
################################################################################

variable "domain_name" {
  description = "Domain shared by the public and private hosted zones"
  type        = string
}

variable "create_public_zone" {
  description = "Create the public hosted zone. Set false to use an existing one."
  type        = bool
  default     = true
}

################################################################################
# ALB - shared
################################################################################

variable "alb_listener_port" {
  description = "Port the ALB listens on for client traffic"
  type        = number
  default     = 80
}

variable "alb_enable_deletion_protection" {
  description = "Block terraform destroy on the load balancers"
  type        = bool
  default     = false
}

variable "alb_environment" {
  description = "Environment tag applied to the load balancers"
  type        = string
  default     = "Development"
}

################################################################################
# ALB - health check
################################################################################

variable "alb_health_check_path" {
  description = "Path the ALB requests to decide whether a target is healthy"
  type        = string
  default     = "/"
}

variable "alb_health_check_matcher" {
  description = "HTTP status codes counted as healthy"
  type        = string
  default     = "200-399"
}

variable "alb_health_check_interval" {
  description = "Seconds between health checks"
  type        = number
  default     = 30
}

variable "alb_health_check_timeout" {
  description = "Seconds to wait for a health check response"
  type        = number
  default     = 5
}

variable "alb_healthy_threshold" {
  description = "Consecutive successes before a target is marked healthy"
  type        = number
  default     = 3
}

variable "alb_unhealthy_threshold" {
  description = "Consecutive failures before a target is marked unhealthy"
  type        = number
  default     = 3
}

################################################################################
# Customer ALB (Singapore)
################################################################################

variable "customer_alb_name" {
  description = "Name of the customer ALB"
  type        = string
  default     = "customer-profile-alb"
}

variable "customer_target_group_name" {
  description = "Name of the customer target group"
  type        = string
  default     = "customer-tg"
}

variable "customer_app_port" {
  description = "Port the customer application listens on"
  type        = number
  default     = 9001
}

################################################################################
# Account ALB (Tokyo)
################################################################################

variable "account_alb_name" {
  description = "Name of the account ALB"
  type        = string
  default     = "account-alb"
}

variable "account_target_group_name" {
  description = "Name of the account target group"
  type        = string
  default     = "account-tg"
}

variable "account_app_port" {
  description = "Port the account application listens on"
  type        = number
  default     = 9002
}

################################################################################
# Statement ALB (Ireland)
################################################################################

variable "statement_alb_name" {
  description = "Name of the statement ALB"
  type        = string
  default     = "statement-alb"
}

variable "statement_target_group_name" {
  description = "Name of the statement target group"
  type        = string
  default     = "statement-tg"
}

variable "statement_app_port" {
  description = "Port the statement application listens on"
  type        = number
  default     = 9003
}

variable "account_alb_sg_name" {
  type    = string
  default = "account-alb-sg"
}

variable "statement_alb_sg_name" {
  type    = string
  default = "statement-alb-sg"
}
variable "customer_alb_sg_name" {
  type    = string
  default = "customer-alb-sg"
}
