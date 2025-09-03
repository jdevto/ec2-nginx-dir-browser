# EC2 Nginx Directory Browser with robots.txt
# Terraform configuration for Amazon Linux 2

resource "random_string" "suffix" {
  length  = 4
  special = false
  upper   = false
}

locals {
  # VPC Configuration
  azs             = ["ap-southeast-2a", "ap-southeast-2b", "ap-southeast-2c"]
  name            = "cltest"
  base_name       = "${local.name}-${random_string.suffix.result}"
  private_subnets = ["10.0.101.0/24", "10.0.102.0/24", "10.0.103.0/24"]
  public_subnets  = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
  vpc_cidr        = "10.0.0.0/16"

  tags = {
    Environment = "dev"
    ManagedBy   = "terraform"
  }

}

# Get current user's public IP
data "http" "my_public_ip" {
  url = "https://checkip.amazonaws.com/"
}
