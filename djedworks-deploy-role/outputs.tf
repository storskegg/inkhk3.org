output "role_arn" {
  description = "ARN of the deploy role."
  value       = aws_iam_role.deploy.arn
}

output "boundary_arn" {
  description = "ARN of the permissions boundary."
  value       = aws_iam_policy.boundary.arn
}

output "boundary_chars" {
  description = "Size of the boundary as IAM counts it (non-whitespace characters; the limit is 6144)."
  value       = length(replace(replace(replace(aws_iam_policy.boundary.policy, " ", ""), "\n", ""), "\t", ""))
}

output "aws_config_profile" {
  description = "Paste into ~/.aws/config (not a secret)."
  value       = <<-EOT
    [profile web-djedworks-deploy]
    role_arn = ${aws_iam_role.deploy.arn}
    source_profile = default
    region = us-east-2
    duration_seconds = 3600
    source_identity = web-djedworks-deploy
  EOT
}
