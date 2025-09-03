module "ec2-server" {
  source = "tfstack/ec2-server/aws"

  vpc_id    = module.vpc.vpc_id
  subnet_id = module.vpc.private_subnet_ids[0]

  name       = "${local.base_name}-server"
  enable_ssm = true

  ebs_volumes = [
    {
      device_name = "/dev/xvdf"
      volume_size = 10
      volume_type = "gp3"
      encrypted   = true
      tags        = { Purpose = "content" }
    }
  ]

  user_data = templatefile("${path.module}/external/user_data.sh", {
    ebs_device = "/dev/xvdf"
    mount_path = "/mnt"
    hostname   = "${local.base_name}-ec2-server"
  })

  instance_tags = local.tags
}

module "ec2_client" {
  source = "tfstack/jumphost/aws"

  name      = "${local.base_name}-client"
  subnet_id = module.vpc.private_subnet_ids[0]
  vpc_id    = module.vpc.vpc_id

  create_security_group  = false
  vpc_security_group_ids = [aws_security_group.ec2_client_sg.id]
  allowed_cidr_blocks    = ["${trimspace(data.http.my_public_ip.response_body)}/32"]
  assign_eip             = false

  user_data_extra = <<-EOT
    hostname ${local.base_name}-ec2-client
    yum install -y mtr nc curl
  EOT

  tags = local.tags
}
