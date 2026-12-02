# Offline plan of the whole root with mocked AWS providers (no credentials, no AWS calls):
#   cd djedworks && terraform init -backend=false && terraform test
# Assertions cannot look inside child modules; route53.tftest.hcl and cloudfront.tftest.hcl load the modules
# directly with the same inputs as main.tf (keep them in step; check-no-inkhk3.sh greps main.tf for the literals).
mock_provider "aws" {
  mock_data "aws_route53_zone" {
    defaults = {
      zone_id      = "Z01311483TV1YAKLL9B3O"
      name_servers = ["ns-1.example.", "ns-2.example."]
    }
  }
}

mock_provider "aws" {
  alias = "acm"
}

run "root_plans_with_defaults" {
  command = plan

  override_resource {
    target          = module.route53.aws_acm_certificate.cert
    override_during = plan
    values = {
      arn = "arn:aws:acm:us-east-1:076479453187:certificate/00000000-0000-0000-0000-000000000000"
      domain_validation_options = [
        { domain_name = "djedworks.com", resource_record_name = "_a.djedworks.com.", resource_record_type = "CNAME", resource_record_value = "_a.acm-validations.aws." },
        { domain_name = "www.djedworks.com", resource_record_name = "_b.www.djedworks.com.", resource_record_type = "CNAME", resource_record_value = "_b.acm-validations.aws." },
      ]
    }
  }

  assert {
    condition     = var.hsts_max_age_sec == 300
    error_message = "HSTS max-age must default to 300"
  }

  assert {
    condition     = output.bucket == "static-site-djedworks-com" && output.function_name == "djedworks-com-viewer-request"
    error_message = "bucket and function names"
  }
}

run "hsts_rejects_negative" {
  command = plan

  override_resource {
    target          = module.route53.aws_acm_certificate.cert
    override_during = plan
    values = {
      arn = "arn:aws:acm:us-east-1:076479453187:certificate/00000000-0000-0000-0000-000000000000"
      domain_validation_options = [
        { domain_name = "djedworks.com", resource_record_name = "_a.djedworks.com.", resource_record_type = "CNAME", resource_record_value = "_a.acm-validations.aws." },
        { domain_name = "www.djedworks.com", resource_record_name = "_b.www.djedworks.com.", resource_record_type = "CNAME", resource_record_value = "_b.acm-validations.aws." },
      ]
    }
  }
  variables {
    hsts_max_age_sec = -1
  }
  expect_failures = [var.hsts_max_age_sec]
}
