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

run "dnssec_defaults_create_nothing" {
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

  variables {
    dnssec_signing         = false
    dnssec_ds_at_registrar = false
  }

  assert {
    condition = (
      length(aws_kms_key.dnssec) == 0 &&
      length(aws_kms_alias.dnssec) == 0 &&
      length(aws_route53_key_signing_key.ksk) == 0 &&
      length(aws_route53_hosted_zone_dnssec.zone) == 0 &&
      length(aws_route53domains_delegation_signer_record.ds) == 0
    )
    error_message = "with both DNSSEC variables false, dnssec.tf creates nothing"
  }
}

run "dnssec_stage1_signs_without_ds" {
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

  variables {
    dnssec_signing         = true
    dnssec_ds_at_registrar = false
  }

  assert {
    condition = (
      length(aws_kms_key.dnssec) == 1 &&
      aws_kms_key.dnssec[0].customer_master_key_spec == "ECC_NIST_P256" &&
      aws_kms_key.dnssec[0].key_usage == "SIGN_VERIFY" &&
      aws_kms_key.dnssec[0].deletion_window_in_days == 30 &&
      aws_kms_alias.dnssec[0].name == "alias/djedworks-com-dnssec" &&
      length(aws_route53_key_signing_key.ksk) == 1 &&
      aws_route53_key_signing_key.ksk[0].name == "djedworks_com_ksk" &&
      aws_route53_key_signing_key.ksk[0].status == "ACTIVE" &&
      length(aws_route53_hosted_zone_dnssec.zone) == 1
    )
    error_message = "stage 1 creates the key, alias, KSK and zone signing"
  }

  assert {
    condition     = length(aws_route53domains_delegation_signer_record.ds) == 0
    error_message = "stage 1 must not create the DS record"
  }

  assert {
    condition = (
      strcontains(aws_kms_key.dnssec[0].policy, "dnssec-route53.amazonaws.com") &&
      strcontains(aws_kms_key.dnssec[0].policy, "kms:CreateGrant") &&
      strcontains(aws_kms_key.dnssec[0].policy, "kms:GrantIsForAWSResource") &&
      strcontains(aws_kms_key.dnssec[0].policy, "arn:aws:iam::076479453187:root")
    )
    error_message = "key policy: account admin, Route 53 service sign and grant statements"
  }
}

run "dnssec_ds_without_signing_fails" {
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

  variables {
    dnssec_signing         = false
    dnssec_ds_at_registrar = true
  }
  expect_failures = [var.dnssec_ds_at_registrar]
}

run "dnssec_both_on_creates_ds" {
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

  variables {
    dnssec_signing         = true
    dnssec_ds_at_registrar = true
  }

  assert {
    condition     = length(aws_route53domains_delegation_signer_record.ds) == 1 && aws_route53domains_delegation_signer_record.ds[0].domain_name == "djedworks.com"
    error_message = "both stages on create the DS record for djedworks.com"
  }
}
