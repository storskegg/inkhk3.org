variable "domain_name" {
  description = "Route53 domain name"
  type = string
}

variable "cloudfront_domain_name" {
  description = "Cloudfront domain name"
  type = string
}

variable "cloudfront_zone_id" {
  description = "Cloudfront zone id"
  type = string
}

variable "certificate_sans" {
  description = "Subject alternative names of the certificate. null means the default, the wildcard (*.domain_name); [] means none."
  type        = list(string)
  default     = null
}

variable "enable_ipv6_aliases" {
  description = "Also create AAAA alias records for the apex and www"
  type        = bool
  default     = false
}

variable "caa_records" {
  description = "CAA record values at the apex, e.g. [\"0 issue \\\"amazon.com\\\"\"]. Empty means no CAA record set."
  type        = list(string)
  default     = []
}

variable "caa_ttl" {
  description = "TTL of the CAA record set"
  type        = number
  default     = 300
}
