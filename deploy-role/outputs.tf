output "role_arn" {
  description = "ARN of the deploy role."
  value       = aws_iam_role.deploy.arn
}

output "boundary_arn" {
  description = "ARN of the permissions boundary."
  value       = aws_iam_policy.boundary.arn
}

output "aws_config_profile" {
  description = "Paste into ~/.aws/config (not a secret)."
  value       = <<-EOT
    [profile web-site-deploy]
    role_arn = ${aws_iam_role.deploy.arn}
    source_profile = default
    region = us-east-2
    duration_seconds = 3600
    source_identity = web-site-deploy
    ${var.mfa_serial != "" ? "mfa_serial = ${var.mfa_serial}" : "# mfa_serial not set"}
  EOT
}
