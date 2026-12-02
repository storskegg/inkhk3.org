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

# The route53 module with the inputs of djedworks/main.tf.
run "djedworks_dns" {
  command = plan

  module {
    source = "../modules/route53"
  }

  providers = {
    aws     = aws
    aws.acm = aws.acm
  }

  override_resource {
    target          = aws_acm_certificate.cert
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
    domain_name            = "djedworks.com"
    cloudfront_domain_name = "d111111abcdef8.cloudfront.net"
    cloudfront_zone_id     = "Z2FDTNDATAQYW2"
    certificate_sans       = ["www.djedworks.com"]
    enable_ipv6_aliases    = true
    caa_records            = ["0 issue \"amazon.com\"", "0 issuewild \";\""]
  }

  assert {
    condition     = aws_acm_certificate.cert.domain_name == "djedworks.com" && toset(aws_acm_certificate.cert.subject_alternative_names) == toset(["www.djedworks.com"])
    error_message = "certificate must be the apex plus www only"
  }

  assert {
    condition     = !anytrue([for s in concat([aws_acm_certificate.cert.domain_name], tolist(aws_acm_certificate.cert.subject_alternative_names)) : strcontains(s, "*")])
    error_message = "no wildcard anywhere in the certificate"
  }

  assert {
    condition     = aws_route53_record.root_alias.type == "A" && aws_route53_record.www_alias.type == "A" && aws_route53_record.root_alias_ipv6[0].type == "AAAA" && aws_route53_record.www_alias_ipv6[0].type == "AAAA" && length(aws_route53_record.root_alias_ipv6) == 1 && length(aws_route53_record.www_alias_ipv6) == 1
    error_message = "A and AAAA for the apex and www"
  }

  assert {
    condition     = aws_route53_record.root_alias_ipv6[0].name == "djedworks.com" && aws_route53_record.www_alias_ipv6[0].name == "www.djedworks.com"
    error_message = "AAAA names"
  }

  assert {
    condition     = length(aws_route53_record.caa) == 1 && aws_route53_record.caa[0].type == "CAA" && aws_route53_record.caa[0].name == "djedworks.com" && toset(aws_route53_record.caa[0].records) == toset(["0 issue \"amazon.com\"", "0 issuewild \";\""])
    error_message = "CAA at the apex: issue amazon.com, issuewild ;"
  }

  assert {
    condition = alltrue([
      for t in concat(
        [aws_route53_record.root_alias.type, aws_route53_record.www_alias.type],
        [for r in aws_route53_record.root_alias_ipv6 : r.type],
        [for r in aws_route53_record.www_alias_ipv6 : r.type],
        [for r in aws_route53_record.caa : r.type],
        [for k, r in aws_route53_record.cert_validation : r.type]
      ) : contains(["A", "AAAA", "CAA", "CNAME"], t)
    ])
    error_message = "only A, AAAA, CAA and CNAME records (no MX, TXT, NS, SPF, DMARC)"
  }

  assert {
    condition     = length(aws_route53_record.cert_validation) == 2
    error_message = "one validation CNAME per name"
  }
}

# The defaults must stay today's inkhk3.org values: wildcard SAN, no AAAA, no CAA.
run "module_defaults_unchanged" {
  command = plan

  module {
    source = "../modules/route53"
  }

  providers = {
    aws     = aws
    aws.acm = aws.acm
  }

  variables {
    domain_name            = "inkhk3.org"
    cloudfront_domain_name = "d111111abcdef8.cloudfront.net"
    cloudfront_zone_id     = "Z2FDTNDATAQYW2"
  }

  override_resource {
    target          = aws_acm_certificate.cert
    override_during = plan
    values = {
      arn = "arn:aws:acm:us-east-1:076479453187:certificate/00000000-0000-0000-0000-000000000001"
      domain_validation_options = [
        { domain_name = "inkhk3.org", resource_record_name = "_a.inkhk3.org.", resource_record_type = "CNAME", resource_record_value = "_a.acm-validations.aws." },
        { domain_name = "*.inkhk3.org", resource_record_name = "_a.inkhk3.org.", resource_record_type = "CNAME", resource_record_value = "_a.acm-validations.aws." },
      ]
    }
  }

  assert {
    condition     = toset(aws_acm_certificate.cert.subject_alternative_names) == toset(["*.inkhk3.org"]) && length(aws_route53_record.root_alias_ipv6) == 0 && length(aws_route53_record.caa) == 0
    error_message = "defaults must equal the inkhk3.org values"
  }
}
