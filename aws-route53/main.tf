terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }
}

provider "aws" {
  profile = "personal"
  region  = "ap-northeast-1"

  default_tags {
    tags = {
      Project = "network-layers-book"
      Chapter = "18"
    }
  }
}

variable "zone_name" {
  type    = string
  default = "network-layers-book.example"
}

# ---- パブリックホストゾーン（権威サーバー） ----

resource "aws_route53_zone" "public" {
  name    = var.zone_name
  comment = "network-layers-book ch18"
}

resource "aws_route53_record" "www" {
  zone_id = aws_route53_zone.public.zone_id
  name    = "www.${var.zone_name}"
  type    = "A"
  ttl     = 300
  records = ["192.0.2.10"]
}

# apex のエイリアスレコード。指し先は、同じホストゾーンの www の A レコード
resource "aws_route53_record" "apex" {
  zone_id = aws_route53_zone.public.zone_id
  name    = var.zone_name
  type    = "A"

  alias {
    name                   = aws_route53_record.www.fqdn
    zone_id                = aws_route53_zone.public.zone_id
    evaluate_target_health = false
  }
}

output "zone_id" {
  value = aws_route53_zone.public.zone_id
}

output "name_servers" {
  value = aws_route53_zone.public.name_servers
}
