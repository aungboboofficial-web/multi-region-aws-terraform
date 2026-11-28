################################################################################
# SSH key pairs
#
# Key pairs are REGIONAL, so each aws_key_pair needs the provider alias for
# the region its instances run in. The tls_private_key resources need no
# provider - that provider has no region or credentials.
#
# WARNING: private keys are stored in terraform.tfstate in PLAINTEXT.
# `sensitive = true` only hides them from console output. Keep the state file
# out of git and use an encrypted remote backend for anything real.
################################################################################

################################################################################
# Singapore - bastion and customer_profile share a region and a VPC
################################################################################

resource "tls_private_key" "bastion" {
  algorithm = "ED25519"
}

resource "aws_key_pair" "bastion" {
  provider = aws.singapore

  key_name   = "bastion-ssh-key"
  public_key = tls_private_key.bastion.public_key_openssh

  tags = var.tags
}

resource "tls_private_key" "customer_profile" {
  algorithm = "ED25519"
}

resource "aws_key_pair" "customer_profile" {
  provider = aws.singapore

  key_name   = "customer-profile-ssh-key"
  public_key = tls_private_key.customer_profile.public_key_openssh

  tags = var.tags
}

################################################################################
# Tokyo
################################################################################

resource "tls_private_key" "account" {
  algorithm = "ED25519"
}

resource "aws_key_pair" "account" {
  provider = aws.tokyo

  key_name   = "account-ssh-key"
  public_key = tls_private_key.account.public_key_openssh

  tags = var.tags
}

################################################################################
# Ireland
################################################################################

resource "tls_private_key" "statement" {
  algorithm = "ED25519"
}

resource "aws_key_pair" "statement" {
  provider = aws.ireland

  key_name   = "statement-ssh-key"
  public_key = tls_private_key.statement.public_key_openssh

  tags = var.tags
}

################################################################################
# Extracting the keys after apply:
#
#   terraform output -raw bastion_private_key          > bastion.pem
#   terraform output -raw customer_profile_private_key > customer-profile.pem
#   terraform output -raw account_private_key          > account.pem
#   terraform output -raw statement_private_key        > statement.pem
#   chmod 400 *.pem
################################################################################
