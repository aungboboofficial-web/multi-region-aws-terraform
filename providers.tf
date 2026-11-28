provider "aws" {
  alias   = "singapore"
  region  = "ap-southeast-1"
  profile = "master-iam-admin"
}

provider "aws" {
  alias   = "tokyo"
  region  = "ap-northeast-1"
  profile = "master-iam-admin"
}

provider "aws" {
  alias   = "ireland"
  region  = "eu-west-1"
  profile = "master-iam-admin"
}