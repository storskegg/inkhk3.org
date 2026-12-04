# DNSSEC for djedworks.com, in two stages, each its own later apply after the site exists. Admin work only: the deploy
# role cannot touch KMS or the registrar. Order and rollback are in README.md ("DNSSEC").
#   1. dnssec_signing         : KMS key (us-east-1), Route 53 key-signing key, zone signing. No DS yet.
#   2. dnssec_ds_at_registrar : the DS record at the registrar. Never before the zone is signed (a DS without a signed
#                               zone makes validating resolvers fail the whole domain).

variable "dnssec_signing" {
  description = "Stage 1: create the KMS key and key-signing key and sign the zone. Leave false until the site's first apply is done."
  type        = bool
  default     = true # stage 1, 2026-12-04
}

variable "dnssec_ds_at_registrar" {
  description = "Stage 2: publish the DS record at the registrar. Requires dnssec_signing = true, and wait at least the zone's longest TTL (NS: 2 days) after signing starts."
  type        = bool
  default     = true # stage 2, 2026-12-04 (the user's call, before the 2-day wait)

  validation {
    condition     = !var.dnssec_ds_at_registrar || var.dnssec_signing
    error_message = "dnssec_ds_at_registrar needs dnssec_signing = true: never publish a DS before the zone is signed."
  }
}

locals {
  dnssec_account_id = "076479453187"
}

resource "aws_kms_key" "dnssec" {
  count    = var.dnssec_signing ? 1 : 0
  provider = aws.acm # us-east-1: Route 53 DNSSEC keys must live there

  description              = "DNSSEC key-signing key for djedworks.com"
  customer_master_key_spec = "ECC_NIST_P256"
  key_usage                = "SIGN_VERIFY"
  deletion_window_in_days  = 30

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AccountAdmin"
        Effect    = "Allow"
        Principal = { AWS = "arn:aws:iam::${local.dnssec_account_id}:root" }
        Action    = "kms:*"
        Resource  = "*"
      },
      {
        Sid       = "Route53DnssecSign"
        Effect    = "Allow"
        Principal = { Service = "dnssec-route53.amazonaws.com" }
        Action    = ["kms:DescribeKey", "kms:GetPublicKey", "kms:Sign"]
        Resource  = "*"
        Condition = {
          StringEquals = { "aws:SourceAccount" = local.dnssec_account_id }
          ArnLike      = { "aws:SourceArn" = "arn:aws:route53:::hostedzone/*" }
        }
      },
      {
        Sid       = "Route53DnssecGrant"
        Effect    = "Allow"
        Principal = { Service = "dnssec-route53.amazonaws.com" }
        Action    = "kms:CreateGrant"
        Resource  = "*"
        Condition = {
          StringEquals = { "aws:SourceAccount" = local.dnssec_account_id }
          Bool         = { "kms:GrantIsForAWSResource" = "true" }
        }
      },
    ]
  })

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_kms_alias" "dnssec" {
  count    = var.dnssec_signing ? 1 : 0
  provider = aws.acm

  name          = "alias/djedworks-com-dnssec"
  target_key_id = aws_kms_key.dnssec[0].key_id
}

resource "aws_route53_key_signing_key" "ksk" {
  count = var.dnssec_signing ? 1 : 0

  name                       = "djedworks_com_ksk"
  hosted_zone_id             = module.route53.zone_id
  key_management_service_arn = aws_kms_key.dnssec[0].arn
  status                     = "ACTIVE"

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_route53_hosted_zone_dnssec" "zone" {
  count          = var.dnssec_signing ? 1 : 0
  hosted_zone_id = aws_route53_key_signing_key.ksk[0].hosted_zone_id

  depends_on = [aws_route53_key_signing_key.ksk]

  lifecycle {
    prevent_destroy = true
  }
}

# Stage 2. The registrar API lives in us-east-1. The precondition repeats the variable validation next to the resource.
resource "aws_route53domains_delegation_signer_record" "ds" {
  count    = var.dnssec_ds_at_registrar ? 1 : 0
  provider = aws.acm

  domain_name = "djedworks.com"

  signing_attributes {
    algorithm  = tonumber(aws_route53_key_signing_key.ksk[0].signing_algorithm_type)
    flags      = aws_route53_key_signing_key.ksk[0].flag
    public_key = aws_route53_key_signing_key.ksk[0].public_key
  }

  depends_on = [aws_route53_hosted_zone_dnssec.zone]

  lifecycle {
    precondition {
      condition     = var.dnssec_signing
      error_message = "dnssec_ds_at_registrar needs dnssec_signing = true: never publish a DS before the zone is signed."
    }
  }
}

output "dnssec_ds_record" {
  description = "DS record of the key-signing key (only when dnssec_signing is on)"
  value       = one(aws_route53_key_signing_key.ksk[*].ds_record)
}

output "dnssec_key_arn" {
  description = "ARN of the DNSSEC KMS key (only when dnssec_signing is on)"
  value       = one(aws_kms_key.dnssec[*].arn)
}

# The DS was created at the registrar on 2026-12-04 (ADD_DNSSEC SUCCESSFUL), but that apply ended with a read error, so
# Terraform's state lacks it. This adopts the existing key instead of registering it a second time. Key tag 24978,
# algorithm 13, digest type 2. A plan must show "1 to import, 0 to add, 0 to change, 0 to destroy" before any apply.
import {
  to = aws_route53domains_delegation_signer_record.ds[0]
  id = "djedworks.com,257-3-13-HWq2BRrwbvfScup/IXi/SNg+3d75yZiCGuRzgRWP2sK/1evUEoeEkcvFa8HMdG4kVo+UxQOGL0QNfolu5M1Mmg=="
}
