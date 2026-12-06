variable "deployer_user_arn" {
  description = "ARN of the IAM user that may assume the role. No default on purpose: set it in a local, gitignored terraform.tfvars (see ../djedworks/README.md)."
  type        = string

  validation {
    condition     = can(regex("^arn:aws:iam::076479453187:user/[A-Za-z0-9+=,.@_/-]+$", var.deployer_user_arn))
    error_message = "deployer_user_arn must be the ARN of an IAM user in account 076479453187."
  }
}

variable "require_mfa" {
  description = "Require aws:MultiFactorAuthPresent in the trust policy. Off by default (aws login sessions may not carry MFA context)."
  type        = bool
  default     = false
}

# The IDs below exist only after the first apply of ../djedworks (its outputs). No defaults on purpose.
variable "distribution_id" {
  description = "CloudFront distribution ID (output distribution_id of djedworks/)."
  type        = string

  validation {
    condition     = can(regex("^E[A-Z0-9]{8,20}$", var.distribution_id))
    error_message = "distribution_id must look like E1ABCDEF234567."
  }
}

variable "zone_id" {
  description = "Route 53 hosted zone ID of djedworks.com (output zone_id of djedworks/)."
  type        = string

  validation {
    condition     = can(regex("^Z[A-Z0-9]{8,32}$", var.zone_id))
    error_message = "zone_id must look like Z0123456789ABCDEFGHIJ."
  }
}

variable "cache_policy_id" {
  description = "CloudFront cache policy ID (output cache_policy_id of djedworks/)."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", var.cache_policy_id))
    error_message = "cache_policy_id must be a lower-case UUID."
  }
}

variable "response_headers_policy_id" {
  description = "CloudFront response headers policy ID (output response_headers_policy_id of djedworks/)."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", var.response_headers_policy_id))
    error_message = "response_headers_policy_id must be a lower-case UUID."
  }
}

variable "origin_access_control_id" {
  description = "CloudFront origin access control ID (output origin_access_control_id of djedworks/)."
  type        = string

  validation {
    condition     = can(regex("^E[A-Z0-9]{8,20}$", var.origin_access_control_id))
    error_message = "origin_access_control_id must look like E1ABCDEF234567."
  }
}

variable "certificate_id" {
  description = "ACM certificate ID in us-east-1, the last part of the ARN (output certificate_id of djedworks/)."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", var.certificate_id))
    error_message = "certificate_id must be a lower-case UUID."
  }
}
