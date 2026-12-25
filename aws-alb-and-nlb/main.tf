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
      Chapter = "17"
    }
  }
}

# 自分の外向きの IP アドレス（例: 203.0.113.5/32）。ファイルに書かず -var で渡す
variable "my_ip" {
  type = string
}

# false にすると、api のターゲットグループからインスタンスが外れる（503）
variable "register_api" {
  type    = bool
  default = true
}

# false にすると、ALB からインスタンスの 80 番への許可がなくなる（504）
variable "allow_alb" {
  type    = bool
  default = true
}

variable "enable_nlb" {
  type    = bool
  default = false
}

data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

resource "aws_vpc" "main" {
  cidr_block           = "10.17.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = "ch17-vpc" }
}

# ALB は、2つ以上のアベイラビリティーゾーンのサブネットが要る
resource "aws_subnet" "public" {
  for_each = {
    web = { cidr = "10.17.1.0/24", az = "ap-northeast-1a" }
    api = { cidr = "10.17.2.0/24", az = "ap-northeast-1c" }
  }

  vpc_id            = aws_vpc.main.id
  cidr_block        = each.value.cidr
  availability_zone = each.value.az

  tags = { Name = "ch17-${each.key}" }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }
}

resource "aws_route_table_association" "public" {
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

resource "aws_security_group" "alb" {
  name        = "ch17-alb"
  description = "chapter 17 ALB"
  vpc_id      = aws_vpc.main.id
}

resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  security_group_id = aws_security_group.alb.id
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = var.my_ip
}

resource "aws_vpc_security_group_egress_rule" "alb_all" {
  security_group_id = aws_security_group.alb.id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_security_group" "instance" {
  name        = "ch17-instance"
  description = "chapter 17 targets"
  vpc_id      = aws_vpc.main.id
}

# 送信元は IP アドレスではなく、ALB のセキュリティグループ
resource "aws_vpc_security_group_ingress_rule" "from_alb" {
  count = var.allow_alb ? 1 : 0

  security_group_id            = aws_security_group.instance.id
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
  referenced_security_group_id = aws_security_group.alb.id
}

resource "aws_vpc_security_group_egress_rule" "instance_all" {
  security_group_id = aws_security_group.instance.id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_iam_role" "ssm" {
  name = "network-layers-ch17-ssm"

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
  name = "network-layers-ch17-ssm"
  role = aws_iam_role.ssm.name
}

resource "aws_instance" "app" {
  for_each = aws_subnet.public

  ami                         = data.aws_ssm_parameter.al2023.value
  instance_type               = "t4g.micro"
  subnet_id                   = each.value.id
  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.instance.id]
  iam_instance_profile        = aws_iam_instance_profile.ssm.name
  user_data                   = templatefile("${path.module}/user_data.sh", { name = each.key })

  tags = { Name = "ch17-${each.key}" }

  root_block_device {
    tags = { Project = "network-layers-book", Chapter = "17" }
  }

  depends_on = [aws_route_table_association.public, aws_vpc_security_group_egress_rule.instance_all]
}

resource "aws_lb" "alb" {
  name               = "network-layers-ch17"
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = [for s in aws_subnet.public : s.id]

  depends_on = [aws_internet_gateway.main]
}

resource "aws_lb_target_group" "alb" {
  for_each = toset(["web", "api"])

  name                 = "ch17-${each.key}"
  port                 = 80
  protocol             = "HTTP"
  vpc_id               = aws_vpc.main.id
  deregistration_delay = 10
}

resource "aws_lb_target_group_attachment" "web" {
  target_group_arn = aws_lb_target_group.alb["web"].arn
  target_id        = aws_instance.app["web"].id
}

resource "aws_lb_target_group_attachment" "api" {
  count = var.register_api ? 1 : 0

  target_group_arn = aws_lb_target_group.alb["api"].arn
  target_id        = aws_instance.app["api"].id
}

resource "aws_lb_listener" "alb_http" {
  load_balancer_arn = aws_lb.alb.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.alb["web"].arn
  }
}

# パスが /api/ で始まるリクエストは api へ
resource "aws_lb_listener_rule" "api" {
  listener_arn = aws_lb_listener.alb_http.arn
  priority     = 10

  condition {
    path_pattern {
      values = ["/api/*"]
    }
  }

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.alb["api"].arn
  }
}

# ここから NLB（enable_nlb = true のときだけ作る）
resource "aws_security_group" "nlb" {
  count = var.enable_nlb ? 1 : 0

  name        = "ch17-nlb"
  description = "chapter 17 NLB"
  vpc_id      = aws_vpc.main.id
}

resource "aws_vpc_security_group_ingress_rule" "nlb_http" {
  count = var.enable_nlb ? 1 : 0

  security_group_id = aws_security_group.nlb[0].id
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = var.my_ip
}

resource "aws_vpc_security_group_egress_rule" "nlb_all" {
  count = var.enable_nlb ? 1 : 0

  security_group_id = aws_security_group.nlb[0].id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_ingress_rule" "from_nlb" {
  count = var.enable_nlb ? 1 : 0

  security_group_id            = aws_security_group.instance.id
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
  referenced_security_group_id = aws_security_group.nlb[0].id
}

resource "aws_lb" "nlb" {
  count = var.enable_nlb ? 1 : 0

  name                             = "network-layers-ch17-nlb"
  load_balancer_type               = "network"
  security_groups                  = [aws_security_group.nlb[0].id]
  subnets                          = [for s in aws_subnet.public : s.id]
  enable_cross_zone_load_balancing = true

  depends_on = [aws_internet_gateway.main]
}

resource "aws_lb_target_group" "nlb" {
  count = var.enable_nlb ? 1 : 0

  name                 = "ch17-nlb"
  port                 = 80
  protocol             = "TCP"
  vpc_id               = aws_vpc.main.id
  deregistration_delay = 10
}

resource "aws_lb_target_group_attachment" "nlb" {
  for_each = var.enable_nlb ? aws_instance.app : {}

  target_group_arn = aws_lb_target_group.nlb[0].arn
  target_id        = each.value.id
}

# NLB のリスナーには、パスで振り分けるルールの欄がない
resource "aws_lb_listener" "nlb_tcp" {
  count = var.enable_nlb ? 1 : 0

  load_balancer_arn = aws_lb.nlb[0].arn
  port              = 80
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.nlb[0].arn
  }
}

output "alb_dns_name" {
  value = aws_lb.alb.dns_name
}

output "nlb_dns_name" {
  value = one(aws_lb.nlb[*].dns_name)
}

output "instance_ids" {
  value = { for k, i in aws_instance.app : k => i.id }
}
