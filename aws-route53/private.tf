# ---- プライベートホストゾーンと、中から名前を引くための EC2 ----

data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

resource "aws_vpc" "main" {
  cidr_block = "10.18.0.0/16"

  # プライベートホストゾーンを使うには、この2つを true にする
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = "ch18-vpc" }
}

resource "aws_subnet" "public" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.18.1.0/24"
  availability_zone = "ap-northeast-1a"

  tags = { Name = "ch18-public" }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = { Name = "ch18-igw" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = { Name = "ch18-public-rt" }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route53_zone" "private" {
  name    = "internal.${var.zone_name}"
  comment = "network-layers-book ch18 private"

  vpc {
    vpc_id = aws_vpc.main.id
  }
}

resource "aws_route53_record" "db" {
  zone_id = aws_route53_zone.private.zone_id
  name    = "db.internal.${var.zone_name}"
  type    = "A"
  ttl     = 300
  records = ["10.18.1.50"]
}

# 受け付けるルールは1つもない。SSM はインスタンスから外への接続を使う
resource "aws_security_group" "instance" {
  name        = "ch18-instance"
  description = "egress only"
  vpc_id      = aws_vpc.main.id
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.instance.id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_iam_role" "ssm" {
  name = "network-layers-ch18-ssm"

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
  name = "network-layers-ch18-ssm"
  role = aws_iam_role.ssm.name
}

resource "aws_instance" "main" {
  ami                         = data.aws_ssm_parameter.al2023.value
  instance_type               = "t4g.micro"
  subnet_id                   = aws_subnet.public.id
  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.instance.id]
  iam_instance_profile        = aws_iam_instance_profile.ssm.name

  tags = { Name = "ch18-instance" }

  root_block_device {
    tags = { Project = "network-layers-book", Chapter = "18" }
  }

  depends_on = [aws_route_table_association.public]
}

output "instance_id" {
  value = aws_instance.main.id
}
