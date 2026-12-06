output "domain_name" {
  value = aws_cloudfront_distribution.s3_distribution.domain_name
}

output "distribution_id" {
  description = "The ID of the CloudFront distribution"
  value       = aws_cloudfront_distribution.s3_distribution.id
}

output "distribution_arn" {
  description = "The ARN of the CloudFront distribution"
  value       = aws_cloudfront_distribution.s3_distribution.arn
}

output "zone_id" {
  value = aws_cloudfront_distribution.s3_distribution.hosted_zone_id
}

output "cache_policy_id" {
  description = "ID of the cache policy"
  value       = aws_cloudfront_cache_policy.site.id
}

output "response_headers_policy_id" {
  description = "ID of the response headers policy"
  value       = aws_cloudfront_response_headers_policy.security_headers.id
}

output "origin_access_control_id" {
  description = "ID of the origin access control"
  value       = aws_cloudfront_origin_access_control.oac.id
}
