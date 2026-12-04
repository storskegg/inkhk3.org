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

  # imports cannot run against mock providers
  override_resource {
    target          = aws_route53_record.mail_txt
    override_during = plan
    values          = {}
  }

  # imports cannot run against mock providers
  override_resource {
    target          = aws_route53_record.mail_mx
    override_during = plan
    values          = {}
  }

  # imports cannot run against mock providers
  override_resource {
    target          = aws_route53_record.mail_dkim1
    override_during = plan
    values          = {}
  }

  # imports cannot run against mock providers
  override_resource {
    target          = aws_route53_record.mail_dkim2
    override_during = plan
    values          = {}
  }

  # imports cannot run against mock providers
  override_resource {
    target          = aws_route53_record.mail_dkim3
    override_during = plan
    values          = {}
  }

  # imports cannot run against mock providers
  override_resource {
    target          = aws_route53_record.mail_dmarc
    override_during = plan
    values          = {}
  }

  assert {
    condition = (aws_route53_record.mail_txt.type == "TXT" && aws_route53_record.mail_txt.name == "djedworks.com" &&
    aws_route53_record.mail_txt.ttl == 300 && aws_route53_record.mail_txt.records == toset(["v=spf1 include:_spf.protonmail.ch ~all", "protonmail-verification=a88349c7b5d4a9e8aaa8128856d814681d72a67e"]))
    error_message = "mail_txt: type, name, ttl or records changed"
  }

  assert {
    condition = (aws_route53_record.mail_mx.type == "MX" && aws_route53_record.mail_mx.name == "djedworks.com" &&
    aws_route53_record.mail_mx.ttl == 300 && aws_route53_record.mail_mx.records == toset(["10 mail.protonmail.ch", "20 mailsec.protonmail.ch"]))
    error_message = "mail_mx: type, name, ttl or records changed"
  }

  assert {
    condition = (aws_route53_record.mail_dkim1.type == "CNAME" && aws_route53_record.mail_dkim1.name == "protonmail._domainkey.djedworks.com" &&
    aws_route53_record.mail_dkim1.ttl == 300 && aws_route53_record.mail_dkim1.records == toset(["protonmail.domainkey.dt47ggsszzh7srdc6qlntlb37xc3gyzzklv7mapmbdjp3w2hachaa.domains.proton.ch."]))
    error_message = "mail_dkim1: type, name, ttl or records changed"
  }

  assert {
    condition = (aws_route53_record.mail_dkim2.type == "CNAME" && aws_route53_record.mail_dkim2.name == "protonmail2._domainkey.djedworks.com" &&
    aws_route53_record.mail_dkim2.ttl == 300 && aws_route53_record.mail_dkim2.records == toset(["protonmail2.domainkey.dt47ggsszzh7srdc6qlntlb37xc3gyzzklv7mapmbdjp3w2hachaa.domains.proton.ch."]))
    error_message = "mail_dkim2: type, name, ttl or records changed"
  }

  assert {
    condition = (aws_route53_record.mail_dkim3.type == "CNAME" && aws_route53_record.mail_dkim3.name == "protonmail3._domainkey.djedworks.com" &&
    aws_route53_record.mail_dkim3.ttl == 300 && aws_route53_record.mail_dkim3.records == toset(["protonmail3.domainkey.dt47ggsszzh7srdc6qlntlb37xc3gyzzklv7mapmbdjp3w2hachaa.domains.proton.ch."]))
    error_message = "mail_dkim3: type, name, ttl or records changed"
  }

  assert {
    condition = (aws_route53_record.mail_dmarc.type == "TXT" && aws_route53_record.mail_dmarc.name == "_dmarc.djedworks.com" &&
    aws_route53_record.mail_dmarc.ttl == 300 && aws_route53_record.mail_dmarc.records == toset(["v=DMARC1; p=quarantine"]))
    error_message = "mail_dmarc: type, name, ttl or records changed"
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
  override_resource {
    target          = aws_route53_record.mail_txt
    override_during = plan
    values          = {}
  }

  override_resource {
    target          = aws_route53_record.mail_mx
    override_during = plan
    values          = {}
  }

  override_resource {
    target          = aws_route53_record.mail_dkim1
    override_during = plan
    values          = {}
  }

  override_resource {
    target          = aws_route53_record.mail_dkim2
    override_during = plan
    values          = {}
  }

  override_resource {
    target          = aws_route53_record.mail_dkim3
    override_during = plan
    values          = {}
  }

  override_resource {
    target          = aws_route53_record.mail_dmarc
    override_during = plan
    values          = {}
  }

  variables {
    hsts_max_age_sec = -1
  }
  expect_failures = [var.hsts_max_age_sec]
}
