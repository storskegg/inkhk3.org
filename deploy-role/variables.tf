variable "deployer_user_arn" {
  description = "ARN of the IAM user that may assume the role. No default on purpose: set it in a local, gitignored terraform.tfvars (see README.md)."
  type        = string

  validation {
    condition     = can(regex("^arn:aws:iam::076479453187:user/[A-Za-z0-9+=,.@_/-]+$", var.deployer_user_arn))
    error_message = "deployer_user_arn must be the ARN of an IAM user in account 076479453187."
  }
}

variable "require_mfa" {
  description = "Require aws:MultiFactorAuthPresent in the trust policy. Off by default: see the comment in main.tf."
  type        = bool
  default     = false
}

# CloudFront cache policies, response headers policies and origin access controls have no tags and no
# names in their ARNs, only IDs, so they can be scoped only once the IDs are known. Until then "*" means
# every policy of that type in the account. After the first apply, set the IDs (README, "Tighten").
variable "cache_policy_id" {
  description = "ID of the CloudFront cache policy the stack manages (inkhk3-org-compressed); * until known."
  type        = string
  default     = "*"
}

variable "response_headers_policy_id" {
  description = "ID of the CloudFront response headers policy the stack manages (Security-Headers-Policy); * until known."
  type        = string
  default     = "*"
}

variable "origin_access_control_id" {
  description = "ID of the CloudFront origin access control the stack manages (inkhk3-org-oac); * until known."
  type        = string
  default     = "*"
}
