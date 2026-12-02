locals {
  account_id   = "076479453187"
  role_name    = "web-djedworks-deploy"
  site_bucket  = "static-site-djedworks-com"
  state_bucket = "inkhk3-terraform-state-076479453187"
  function     = "djedworks-com-viewer-request"

  role_arn = "arn:aws:iam::${local.account_id}:role/${local.role_name}"

  template_vars = {
    account_id                 = local.account_id
    role_arn                   = local.role_arn
    site_bucket                = local.site_bucket
    state_bucket               = local.state_bucket
    function_name              = local.function
    distribution_id            = var.distribution_id
    zone_id                    = var.zone_id
    cache_policy_id            = var.cache_policy_id
    response_headers_policy_id = var.response_headers_policy_id
    origin_access_control_id   = var.origin_access_control_id
    certificate_id             = var.certificate_id
  }

  allow_statements = jsondecode(templatefile("${path.module}/policies/allow.json.tftpl", local.template_vars))
  # Explicit denies live in the boundary only: they win over any later edit of the identity policy.
  deny_statements = jsondecode(templatefile("${path.module}/policies/deny.json.tftpl", local.template_vars))
}

# Boundary = allow + deny; the effective permissions are the intersection with the identity policy.
resource "aws_iam_policy" "boundary" {
  name        = "web-djedworks-deploy-boundary"
  description = "Permissions boundary of ${local.role_name}: the djedworks.com site only, explicit deny on everything else."

  policy = jsonencode({
    Version   = "2012-10-17"
    Statement = concat(local.allow_statements, local.deny_statements)
  })
}

resource "aws_iam_role" "deploy" {
  name                 = local.role_name
  description          = "Everyday plan, update and deploy of djedworks.com (assumed by the deployer user)."
  max_session_duration = 3600
  permissions_boundary = aws_iam_policy.boundary.arn

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      merge(
        {
          Sid       = "DeployerUserMayAssume"
          Effect    = "Allow"
          Principal = { AWS = var.deployer_user_arn }
          Action    = ["sts:AssumeRole", "sts:SetSourceIdentity"]
        },
        var.require_mfa ? { Condition = { Bool = { "aws:MultiFactorAuthPresent" = "true" } } } : {}
      )
    ]
  })
}

resource "aws_iam_role_policy" "deploy" {
  name = "web-djedworks-deploy"
  role = aws_iam_role.deploy.id

  policy = jsonencode({
    Version   = "2012-10-17"
    Statement = local.allow_statements
  })
}
