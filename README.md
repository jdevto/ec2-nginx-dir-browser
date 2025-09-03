# EC2 Nginx Directory Browser

Terraform deployment for nginx on Amazon Linux 2 serving directory listings with `robots.txt` support.

## Features

- Amazon Linux 2 compatible
- Directory listing with nginx autoindex
- `robots.txt` support from mounted paths
- SELinux handling
- EBS volume mounting
- VPC module integration

## Quick Start

```bash
# Deploy
./scripts/deploy.sh

# Verify
INSTANCE_IP=$(terraform output -raw instance_public_ip)
./scripts/verify_deployment.sh $INSTANCE_IP

# Access
curl http://$INSTANCE_IP/robots.txt
curl http://$INSTANCE_IP/
```

## Configuration

Key variables in `variables.tf`:

- `aws_region`: AWS region (default: us-east-1)
- `instance_type`: EC2 instance type (default: t3.small)
- `key_pair_name`: SSH key pair name
- `allowed_cidr_blocks`: Allowed IP ranges
- `create_ebs_volume`: Create EBS volume (default: true)
- `ebs_volume_size`: EBS volume size in GB (default: 10)

## Cleanup

```bash
./scripts/cleanup.sh
```

## Files

- `main.tf` - Main Terraform configuration
- `vpc.tf` - VPC module configuration
- `variables.tf` - Input variables
- `outputs.tf` - Output values
- `user_data.sh` - EC2 setup script
- `scripts/` - Deployment and verification scripts
