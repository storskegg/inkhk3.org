# variable "s3_bucket_domain_name" {
#   description = "S3 bucket domain name (without http/https)"
#   type        = string
# }

variable "s3_bucket_regional_domain_name" {
  description = "S3 bucket regional domain name"
  type = string
}

variable "s3_bucket_default_root_object" {
  description = "this points to index.html, and is used both for default root, and cloudfront error redirection to index"
  type        = string
}

variable "s3_origin_id" {
  description = "S3 origin id"
  type = string
}

variable "price_class" {
  description = "price class"
  type        = string
}

variable "oac_name" {
  description = "Cloudfront Object Access Control Name"
  type = string
}

variable "domain_name" {
  description = "the actual domain name for the site (e.g. yourdomain.com)"
  type = string
}

variable "r53_cert_arn" {
  description = "Route53 Cert ARN"
  type = string
}

# The variables below exist so a second site can reuse this module with its own account-wide names and
# settings. Their defaults are the literal values the inkhk3.org root has always used.

variable "distribution_comment" {
  description = "Comment (description) of the distribution"
  type        = string
  default     = "Distribution for inkhk3.org static s3 site"
}

variable "cache_policy_name" {
  description = "Name of the cache policy (unique account-wide)"
  type        = string
  default     = "inkhk3-org-compressed"
}

variable "response_headers_policy_name" {
  description = "Name of the response headers policy (unique account-wide)"
  type        = string
  default     = "Security-Headers-Policy"
}

variable "oac_description" {
  description = "Description of the origin access control"
  type        = string
  default     = "Policy for inkhk3.org S3+Cloudfront"
}

variable "server_header_value" {
  description = "Value of the Server response header"
  type        = string
  default     = "inkhk3"
}

variable "hsts_max_age_sec" {
  description = "Strict-Transport-Security max-age in seconds"
  type        = number
  default     = 31536000
}

variable "hsts_include_subdomains" {
  description = "Strict-Transport-Security includeSubDomains"
  type        = bool
  default     = true
}

variable "hsts_preload" {
  description = "Strict-Transport-Security preload"
  type        = bool
  default     = true
}

variable "viewer_request_function_arn" {
  description = "ARN of a CloudFront function to run on viewer-request, or null for none"
  type        = string
  default     = null
}
