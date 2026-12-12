variable "deployer_user_arn" {
  description = "ARN of the IAM user that may assume the role. No default on purpose: set it in a local, gitignored terraform.tfvars (see README.md)."
  type        = string

  validation {
    condition     = can(regex("^arn:aws:iam::076479453187:user/[A-Za-z0-9+=,.@_/-]+$", var.deployer_user_arn))
    error_message = "deployer_user_arn must be the ARN of an IAM user in account 076479453187."
  }
}

variable "require_mfa" {
  description = "Require aws:MultiFactorAuthPresent in the trust policy. On by default. The deploy profile must carry `mfa_serial`, so the CLI asks for a code when it assumes the role (DJE-377)."
  type        = bool
  default     = true
}

# CloudFront cache policies, response headers policies and origin access controls have no tags and no
# names in their ARNs, only IDs, so they are scoped by ID. The IDs are not secret.
variable "cache_policy_id" {
  description = "ID of the CloudFront cache policy the stack manages (inkhk3-org-compressed); the real ID."
  type        = string
  default     = "abf2e794-923e-49f3-9a42-eaa749c7a069"
}

variable "response_headers_policy_id" {
  description = "ID of the CloudFront response headers policy the stack manages (Security-Headers-Policy); the real ID."
  type        = string
  default     = "a790f5eb-0806-41fe-a9a5-51d4e96d6770"
}

variable "origin_access_control_id" {
  description = "ID of the CloudFront origin access control the stack manages (inkhk3-org-oac); the real ID."
  type        = string
  default     = "E280HAG6OQNEX2"
}

variable "certificate_id" {
  description = "ID of the ACM certificate (us-east-1) the stack manages; the real ID, the last part of its ARN."
  type        = string
  default     = "e396079e-24f8-4955-afe7-431c24d6bafc"
}

variable "mfa_serial" {
  description = "ARN of the MFA device of the deployer user. Optional: only printed into the aws_config_profile output when set (a public ARN, not a secret)."
  type        = string
  default     = ""
}
