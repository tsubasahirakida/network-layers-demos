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
      Chapter = "19"
    }
  }
}

# CloudFront に付ける Web ACL は us-east-1 に作る
provider "aws" {
  alias   = "us_east_1"
  profile = "personal"
  region  = "us-east-1"

  default_tags {
    tags = {
      Project = "network-layers-book"
      Chapter = "19"
    }
  }
}

# /admin を許す送信元。apply のときに -var で渡し、ファイルには書かない
variable "my_ip" {
  type        = string
  description = "CIDR（例：203.0.113.5/32）"
}

# ---- オリジン（S3。公開しない） ----

resource "aws_s3_bucket" "origin" {
  bucket_prefix = "network-layers-ch19-"
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "origin" {
  bucket = aws_s3_bucket.origin.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_object" "index" {
  bucket       = aws_s3_bucket.origin.id
  key          = "index.html"
  source       = "${path.module}/site/index.html"
  etag         = filemd5("${path.module}/site/index.html")
  content_type = "text/html; charset=utf-8"
}

resource "aws_s3_object" "admin" {
  bucket       = aws_s3_bucket.origin.id
  key          = "admin/index.html"
  source       = "${path.module}/site/admin/index.html"
  etag         = filemd5("${path.module}/site/admin/index.html")
  content_type = "text/html; charset=utf-8"
}

# この CloudFront ディストリビューションにだけ、読み取りを許す
data "aws_iam_policy_document" "origin" {
  statement {
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.origin.arn}/*"]

    principals {
      type        = "Service"
      identifiers = ["cloudfront.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "AWS:SourceArn"
      values   = [aws_cloudfront_distribution.main.arn]
    }
  }
}

resource "aws_s3_bucket_policy" "origin" {
  bucket = aws_s3_bucket.origin.id
  policy = data.aws_iam_policy_document.origin.json

  depends_on = [aws_s3_bucket_public_access_block.origin]
}

# ---- WAF（L7：パスと送信元の IP アドレスを見る） ----

resource "aws_wafv2_ip_set" "admin" {
  provider = aws.us_east_1

  name               = "network-layers-ch19-admin"
  scope              = "CLOUDFRONT"
  ip_address_version = "IPV4"
  addresses          = [var.my_ip]
}

resource "aws_wafv2_web_acl" "main" {
  provider = aws.us_east_1

  name  = "network-layers-ch19"
  scope = "CLOUDFRONT"

  default_action {
    allow {}
  }

  # パスが /admin で始まり、送信元が IP セットに入っていなければブロックする
  rule {
    name     = "admin-only-from-my-ip"
    priority = 0

    action {
      block {}
    }

    statement {
      and_statement {
        statement {
          byte_match_statement {
            search_string         = "/admin"
            positional_constraint = "STARTS_WITH"

            field_to_match {
              uri_path {}
            }

            text_transformation {
              priority = 0
              type     = "URL_DECODE"
            }

            text_transformation {
              priority = 1
              type     = "NORMALIZE_PATH"
            }
          }
        }

        statement {
          not_statement {
            statement {
              ip_set_reference_statement {
                arn = aws_wafv2_ip_set.admin.arn
              }
            }
          }
        }
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = false
      metric_name                = "admin-only-from-my-ip"
      sampled_requests_enabled   = false
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = false
    metric_name                = "network-layers-ch19"
    sampled_requests_enabled   = false
  }
}

# ---- CloudFront ----

resource "aws_cloudfront_origin_access_control" "origin" {
  name                              = "network-layers-ch19"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

# AWS が用意しているキャッシュポリシー
data "aws_cloudfront_cache_policy" "optimized" {
  name = "Managed-CachingOptimized"
}

resource "aws_cloudfront_distribution" "main" {
  enabled             = true
  comment             = "network-layers-book ch19"
  default_root_object = "index.html"
  price_class         = "PriceClass_200"
  web_acl_id          = aws_wafv2_web_acl.main.arn

  # IP セットを IPv4 だけにするため、IPv6 は使わない
  is_ipv6_enabled = false

  origin {
    origin_id                = "s3"
    domain_name              = aws_s3_bucket.origin.bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.origin.id
  }

  default_cache_behavior {
    target_origin_id       = "s3"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    cache_policy_id        = data.aws_cloudfront_cache_policy.optimized.id
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  # 既定の証明書（*.cloudfront.net）。独自ドメインと ACM は使わない
  viewer_certificate {
    cloudfront_default_certificate = true
  }
}

output "domain_name" {
  value = aws_cloudfront_distribution.main.domain_name
}

output "distribution_id" {
  value = aws_cloudfront_distribution.main.id
}
