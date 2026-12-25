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
      Chapter = "15"
    }
  }
}

# false にすると、プライベートサブネットのルートテーブルから NAT Gateway への行が消える
variable "enable_nat_route" {
  type    = bool
  default = true
}

data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

resource "aws_vpc" "main" {
  cidr_block           = "10.15.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = "ch15-vpc" }
}

resource "aws_subnet" "public" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.15.1.0/24"
  availability_zone = "ap-northeast-1a"

  tags = { Name = "ch15-public" }
}

resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.15.2.0/24"
  availability_zone = "ap-northeast-1a"

  tags = { Name = "ch15-private" }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = { Name = "ch15-igw" }
}

resource "aws_eip" "nat" {
  domain = "vpc"

  tags       = { Name = "ch15-nat" }
  depends_on = [aws_internet_gateway.main]
}

# NAT Gateway はパブリックサブネットに置く
resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public.id

  tags       = { Name = "ch15-nat" }
  depends_on = [aws_internet_gateway.main]
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  tags = { Name = "ch15-public-rt" }
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  tags = { Name = "ch15-private-rt" }
}

# 2つのルートテーブルの違いは、この 0.0.0.0/0 の行の送り先だけ
resource "aws_route" "public_default" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.main.id
}

resource "aws_route" "private_default" {
  count = var.enable_nat_route ? 1 : 0

  route_table_id         = aws_route_table.private.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.main.id
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

# この章のセキュリティグループは、外向きだけを許す（受け付けるルールは1つもない）
resource "aws_security_group" "instance" {
  name        = "ch15-instance"
  description = "egress only"
  vpc_id      = aws_vpc.main.id
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.instance.id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

# SSH を使わず、Systems Manager（SSM）からコマンドを実行するための権限
resource "aws_iam_role" "ssm" {
  name = "network-layers-ch15-ssm"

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
  name = "network-layers-ch15-ssm"
  role = aws_iam_role.ssm.name
}

resource "aws_instance" "public" {
  ami                         = data.aws_ssm_parameter.al2023.value
  instance_type               = "t4g.micro"
  subnet_id                   = aws_subnet.public.id
  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.instance.id]
  iam_instance_profile        = aws_iam_instance_profile.ssm.name

  tags = { Name = "ch15-public" }

  root_block_device {
    tags = { Project = "network-layers-book", Chapter = "15" }
  }

  depends_on = [aws_route.public_default, aws_route_table_association.public]
}

resource "aws_instance" "private" {
  ami                         = data.aws_ssm_parameter.al2023.value
  instance_type               = "t4g.micro"
  subnet_id                   = aws_subnet.private.id
  associate_public_ip_address = false
  vpc_security_group_ids      = [aws_security_group.instance.id]
  iam_instance_profile        = aws_iam_instance_profile.ssm.name

  tags = { Name = "ch15-private" }

  root_block_device {
    tags = { Project = "network-layers-book", Chapter = "15" }
  }

  depends_on = [aws_route.private_default, aws_route_table_association.private]
}

output "vpc_id" {
  value = aws_vpc.main.id
}

output "public_instance_id" {
  value = aws_instance.public.id
}

output "private_instance_id" {
  value = aws_instance.private.id
}

output "public_instance_public_ip" {
  value = aws_instance.public.public_ip
}

output "nat_eip" {
  value = aws_eip.nat.public_ip
}
