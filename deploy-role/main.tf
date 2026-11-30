locals {
  account_id      = "076479453187"
  role_name       = "web-site-deploy"
  site_bucket     = "static-site-inkhk3-org"
  state_bucket    = "inkhk3-terraform-state-076479453187"
  distribution_id = "E2VZAEHG902MOO"
  zone_id         = "Z08986072RU1QHKVLYN17"

  role_arn = "arn:aws:iam::${local.account_id}:role/${local.role_name}"

  template_vars = {
    account_id                 = local.account_id
    role_arn                   = local.role_arn
    site_bucket                = local.site_bucket
    state_bucket               = local.state_bucket
    distribution_id            = local.distribution_id
    zone_id                    = local.zone_id
    cache_policy_id            = var.cache_policy_id
    response_headers_policy_id = var.response_headers_policy_id
    origin_access_control_id   = var.origin_access_control_id
    certificate_id             = var.certificate_id
  }

  # What the role may do (identity policy) and, as its envelope, what the permissions boundary allows.
  allow_statements = jsondecode(templatefile("${path.module}/policies/allow.json.tftpl", local.template_vars))
  # Explicit denies, kept in the boundary only: they win over any later edit of the identity policy.
  deny_statements = jsondecode(templatefile("${path.module}/policies/deny.json.tftpl", local.template_vars))
}

# The boundary is allow + deny; the effective permissions are the intersection of it and the identity
# policy, so a mistake in one cannot widen the role beyond the other.
resource "aws_iam_policy" "boundary" {
  name        = "web-site-deploy-boundary"
  description = "Permissions boundary of ${local.role_name}: the site's envelope, and an explicit deny on the accounts stacks, IAM, KMS, Lambda, DynamoDB, Cognito and SES."

  policy = jsonencode({
    Version   = "2012-10-17"
    Statement = concat(local.allow_statements, local.deny_statements)
  })
}

resource "aws_iam_role" "deploy" {
  name                 = local.role_name
  description          = "Everyday plan, apply and deploy of inkhk3.org (assumed by the deployer user)."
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
        # MFA is off by default (var.require_mfa = false). Sessions created with `aws login` may not carry
        # MFA context, so with the condition on, AssumeRole could be refused even for a user who has MFA.
        # Verify at the apply: set require_mfa = true, apply, run `AWS_PROFILE=web-site-deploy aws sts
        # get-caller-identity`; if it is refused, set it back to false.
        var.require_mfa ? { Condition = { Bool = { "aws:MultiFactorAuthPresent" = "true" } } } : {}
      )
    ]
  })
}

resource "aws_iam_role_policy" "deploy" {
  name = "web-site-deploy"
  role = aws_iam_role.deploy.id

  policy = jsonencode({
    Version   = "2012-10-17"
    Statement = local.allow_statements
  })
}
