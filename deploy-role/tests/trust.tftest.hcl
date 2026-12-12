# Offline: renders the trust policy with mocked AWS and checks the MFA condition (DJE-377).
#   cd deploy-role && terraform init -backend=false && terraform test
mock_provider "aws" {}

variables {
  deployer_user_arn = "arn:aws:iam::076479453187:user/example-deployer"
}

run "trust_requires_mfa_by_default" {
  command = plan

  assert {
    condition     = jsondecode(aws_iam_role.deploy.assume_role_policy).Statement[0].Condition.Bool["aws:MultiFactorAuthPresent"] == "true"
    error_message = "with the defaults, the trust policy must require aws:MultiFactorAuthPresent = true"
  }
}

run "trust_without_mfa_when_off" {
  command = plan
  variables {
    require_mfa = false
  }

  assert {
    condition     = !contains(keys(jsondecode(aws_iam_role.deploy.assume_role_policy).Statement[0]), "Condition")
    error_message = "with require_mfa = false, the trust policy must have no Condition"
  }
}
