terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "6.75.0"
    }
  }
}

provider "aws" {
  profile = "personal"
  region  = "ap-northeast-1"

  default_tags {
    tags = {
      Project = "network-layers-book"
      Chapter = "16"
    }
  }
}

# 自分の外向きの IP アドレス（例: 203.0.113.5/32）。ファイルに書かず -var で渡す
variable "my_ip" {
  type = string
}

variable "allow_80" {
  type    = bool
  default = true
}

variable "allow_8080" {
  type    = bool
  default = false
}

# false にすると、セキュリティグループのアウトバウンドのルールがなくなる
variable "allow_egress" {
  type    = bool
  default = true
}

# default: VPC の既定の NACL（全部許可）のまま
# no_outbound: インバウンドは TCP 80 を許可、アウトバウンドは全部拒否
# ephemeral: アウトバウンドに TCP 1024-65535 の許可を足す
variable "nacl_mode" {
  type    = string
  default = "default"

  validation {
    condition     = contains(["default", "no_outbound", "ephemeral"], var.nacl_mode)
    error_message = "nacl_mode は default, no_outbound, ephemeral のどれか"
  }
}

data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

resource "aws_vpc" "main" {
  cidr_block           = "10.16.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = "ch16-vpc" }
}

resource "aws_subnet" "public" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.16.1.0/24"
  availability_zone = "ap-northeast-1a"

  tags = { Name = "ch16-public" }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = { Name = "ch16-igw" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = { Name = "ch16-public-rt" }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_security_group" "web" {
  name        = "ch16-web"
  description = "chapter 16 web server"
  vpc_id      = aws_vpc.main.id
}

resource "aws_vpc_security_group_ingress_rule" "http" {
  count = var.allow_80 ? 1 : 0

  security_group_id = aws_security_group.web.id
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = var.my_ip
}

resource "aws_vpc_security_group_ingress_rule" "http_8080" {
  count = var.allow_8080 ? 1 : 0

  security_group_id = aws_security_group.web.id
  ip_protocol       = "tcp"
  from_port         = 8080
  to_port           = 8080
  cidr_ipv4         = var.my_ip
}

resource "aws_vpc_security_group_egress_rule" "all" {
  count = var.allow_egress ? 1 : 0

  security_group_id = aws_security_group.web.id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_network_acl" "public" {
  count = var.nacl_mode == "default" ? 0 : 1

  vpc_id     = aws_vpc.main.id
  subnet_ids = [aws_subnet.public.id]

  ingress {
    rule_no    = 100
    action     = "allow"
    protocol   = "tcp"
    from_port  = 80
    to_port    = 80
    cidr_block = "0.0.0.0/0"
  }

  dynamic "egress" {
    for_each = var.nacl_mode == "ephemeral" ? [1] : []
    content {
      rule_no    = 100
      action     = "allow"
      protocol   = "tcp"
      from_port  = 1024
      to_port    = 65535
      cidr_block = "0.0.0.0/0"
    }
  }

  tags = { Name = "ch16-nacl" }
}

resource "aws_iam_role" "ssm" {
  name = "network-layers-ch16-ssm"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.ssm.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ssm" {
  name = "network-layers-ch16-ssm"
  role = aws_iam_role.ssm.name
}

resource "aws_instance" "web" {
  ami                         = data.aws_ssm_parameter.al2023.value
  instance_type               = "t4g.micro"
  subnet_id                   = aws_subnet.public.id
  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.web.id]
  iam_instance_profile        = aws_iam_instance_profile.ssm.name
  user_data                   = file("${path.module}/user_data.sh")

  tags = { Name = "ch16-web" }

  root_block_device {
    tags = { Project = "network-layers-book", Chapter = "16" }
  }

  depends_on = [aws_route_table_association.public, aws_vpc_security_group_egress_rule.all]
}

output "instance_id" {
  value = aws_instance.web.id
}

output "public_ip" {
  value = aws_instance.web.public_ip
}
