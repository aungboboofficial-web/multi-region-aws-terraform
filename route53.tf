################################################################################
# Route 53
#
#   PUBLIC zone   ->  cp.<domain>  -> customer ALB   (internet-facing)
#   PRIVATE zone  ->  ac.<domain>  -> account ALB    (internal only)
#                     st.<domain>  -> statement ALB  (internal only)
#
# Both zones carry the same domain name. Inside the associated VPCs the
# private zone answers ALL lookups for this domain and never falls back to
# the public zone, so cp.<domain> does NOT resolve from inside those VPCs.
# That is fine while cp is only meant for external users - if something in
# the VPCs ever needs to reach cp by name, add a copy of the cp record to
# the private zone as well.
#
# Route 53 is global, so every resource uses one provider (aws.singapore).
# The provider's region does not affect where records resolve.
#
# Alias records are AWS-specific: unlike a CNAME they work at the zone apex,
# cost nothing to query, and follow the ALB as its IPs change. Each needs the
# ALB's DNS name AND the ALB's own canonical hosted zone ID - which is not
# the same as your hosted zone ID.
################################################################################

locals {
  cp_fqdn = "customer.${var.domain_name}"
  ac_fqdn = "account.${var.domain_name}"
  st_fqdn = "statement.${var.domain_name}"
}

################################################################################
# PUBLIC hosted zone - customer only
################################################################################

resource "aws_route53_zone" "public" {
  provider = aws.singapore
  count    = var.create_public_zone ? 1 : 0

  name    = var.domain_name
  comment = "Public zone for ${var.domain_name}"

  tags = merge(var.tags, {
    Scope = "public"
  })
}

data "aws_route53_zone" "public" {
  provider = aws.singapore
  count    = var.create_public_zone ? 0 : 1

  name         = var.domain_name
  private_zone = false
}

locals {
  public_zone_id = var.create_public_zone ? aws_route53_zone.public[0].zone_id : data.aws_route53_zone.public[0].zone_id
}

# cp -> customer ALB (public)
resource "aws_route53_record" "cp" {
  provider = aws.singapore

  zone_id = local.public_zone_id
  name    = local.cp_fqdn
  type    = "A"

  alias {
    name                   = module.customer_profile_alb.dns_name
    zone_id                = module.customer_profile_alb.zone_id
    evaluate_target_health = true
  }
}

################################################################################
# PRIVATE hosted zone - account and statement only
################################################################################

resource "aws_route53_zone" "private" {
  provider = aws.singapore

  name    = var.domain_name
  comment = "Private zone for ${var.domain_name} - internal ALBs"

  # A private zone must be created with at least one VPC attached.
  # The others are attached below.
  vpc {
    vpc_id     = module.customer_profile_vpc.vpc_id
    vpc_region = local.singapore_region
  }

  # Required when using separate zone_association resources, otherwise
  # Terraform removes the extra associations on every plan.
  lifecycle {
    ignore_changes = [vpc]
  }

  tags = merge(var.tags, {
    Scope = "private"
  })
}

resource "aws_route53_zone_association" "account" {
  provider = aws.singapore

  zone_id    = aws_route53_zone.private.zone_id
  vpc_id     = module.account_vpc.vpc_id
  vpc_region = local.tokyo_region
}

resource "aws_route53_zone_association" "statement" {
  provider = aws.singapore

  zone_id    = aws_route53_zone.private.zone_id
  vpc_id     = module.statement_vpc.vpc_id
  vpc_region = local.ireland_region
}

# ac -> account ALB (private)
resource "aws_route53_record" "ac" {
  provider = aws.singapore

  zone_id = aws_route53_zone.private.zone_id
  name    = local.ac_fqdn
  type    = "A"

  alias {
    name    = module.account_alb.dns_name
    zone_id = module.account_alb.zone_id

    # Route 53 health checkers sit on the public internet and cannot
    # reach an internal ALB.
    evaluate_target_health = false
  }
}

# st -> statement ALB (private)
resource "aws_route53_record" "st" {
  provider = aws.singapore

  zone_id = aws_route53_zone.private.zone_id
  name    = local.st_fqdn
  type    = "A"

  alias {
    name                   = module.statement_alb.dns_name
    zone_id                = module.statement_alb.zone_id
    evaluate_target_health = false
  }
}
