output "distribution_id" {
  description = "ID of the CloudFront distribution"
  value       = module.cloudfront.distribution_id
}

output "bucket" {
  description = "Name of the site bucket"
  value       = local.s3_bucket_name
}

output "certificate_arn" {
  description = "ARN of the ACM certificate (us-east-1)"
  value       = module.route53.cert_arn
}

output "certificate_id" {
  description = "ID of the ACM certificate, the last part of its ARN"
  value       = element(split("/", module.route53.cert_arn), 1)
}

output "cache_policy_id" {
  description = "ID of the cache policy"
  value       = module.cloudfront.cache_policy_id
}

output "response_headers_policy_id" {
  description = "ID of the response headers policy"
  value       = module.cloudfront.response_headers_policy_id
}

output "origin_access_control_id" {
  description = "ID of the origin access control"
  value       = module.cloudfront.origin_access_control_id
}

output "function_name" {
  description = "Name of the viewer-request CloudFront function"
  value       = aws_cloudfront_function.viewer_request.name
}

output "zone_id" {
  description = "ID of the existing djedworks.com hosted zone (read only)"
  value       = module.route53.zone_id
}
