# Offline: renders the boundary and the identity policy with mocked AWS and checks them.
#   cd djedworks-deploy-role && terraform init -backend=false && terraform test
mock_provider "aws" {}

variables {
  deployer_user_arn          = "arn:aws:iam::076479453187:user/example-deployer"
  distribution_id            = "E1ABCDEF234567"
  zone_id                    = "Z01311483TV1YAKLL9B3O"
  cache_policy_id            = "11111111-2222-3333-4444-555555555555"
  response_headers_policy_id = "66666666-7777-8888-9999-aaaaaaaaaaaa"
  origin_access_control_id   = "E7654321FEDCBA"
  certificate_id             = "bbbbbbbb-cccc-dddd-eeee-ffffffffffff"
}

run "policies" {
  command = plan

  assert {
    condition     = output.boundary_chars <= 6144
    error_message = "boundary over the 6144 character limit of a managed policy"
  }

  # what IAM counts: characters without whitespace
  assert {
    condition     = length(replace(replace(replace(aws_iam_policy.boundary.policy, " ", ""), "\n", ""), "\t", "")) == output.boundary_chars && !strcontains(aws_iam_policy.boundary.policy, "\n")
    error_message = "boundary_chars must be the non-whitespace count of the minified policy"
  }

  assert {
    condition     = length(aws_iam_role_policy.deploy.policy) <= 10240
    error_message = "inline policy over 10240"
  }

  # every Allow of the identity policy is in the boundary, and the boundary's allows are exactly those
  assert {
    condition = alltrue([
      for s in jsondecode(aws_iam_role_policy.deploy.policy).Statement : contains(jsondecode(aws_iam_policy.boundary.policy).Statement, s)
    ]) && length([for s in jsondecode(aws_iam_policy.boundary.policy).Statement : s if s.Effect == "Allow"]) == length(jsondecode(aws_iam_role_policy.deploy.policy).Statement)
    error_message = "every Allow must be in both the identity policy and the boundary"
  }

  # no Allow with a write action on Resource "*"
  assert {
    condition = alltrue([
      for s in jsondecode(aws_iam_role_policy.deploy.policy).Statement : alltrue([
        for a in tolist(try(tolist(s.Action), [s.Action])) : can(regex(":(Get|List|Describe)", a))
      ]) if s.Effect == "Allow" && try(s.Resource == "*", false)
    ])
    error_message = "an Allow on Resource * has a write action"
  }

  # no allow on anything of inkhk3.org, and Route 53 writes are A/AAAA/CNAME only
  assert {
    condition     = !strcontains(join("", [for s in jsondecode(aws_iam_role_policy.deploy.policy).Statement : jsonencode(s)]), "inkhk3.org")
    error_message = "the identity policy must not name inkhk3.org"
  }

  assert {
    condition = alltrue([
      for s in jsondecode(aws_iam_role_policy.deploy.policy).Statement :
      jsondecode(jsonencode(s)).Condition["ForAllValues:StringEquals"]["route53:ChangeResourceRecordSetsRecordTypes"] == ["A", "AAAA", "CNAME"]
      if s.Effect == "Allow" && strcontains(jsonencode(s), "ChangeResourceRecordSets")
    ])
    error_message = "Route 53 writes limited to A, AAAA, CNAME"
  }

  # no create/delete of distributions, certificates, policies, functions (S3 object writes and invalidations excepted)
  assert {
    condition = !anytrue([
      for s in jsondecode(aws_iam_role_policy.deploy.policy).Statement : anytrue([
        for a in tolist(try(tolist(s.Action), [s.Action])) : can(regex("(Create|Delete|Request|Import)", a)) && !startswith(a, "s3:") && !strcontains(a, "CreateInvalidation")
      ]) if s.Effect == "Allow"
    ])
    error_message = "create/delete actions are admin work"
  }
}

run "ids_are_validated" {
  command = plan
  variables {
    distribution_id = "not-an-id"
  }
  expect_failures = [var.distribution_id]
}
