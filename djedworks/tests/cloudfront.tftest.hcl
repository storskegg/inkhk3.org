mock_provider "aws" {}

# The cloudfront module with the inputs of djedworks/main.tf.
run "djedworks_distribution" {
  command = plan

  module {
    source = "../modules/cloudfront"
  }

  variables {
    s3_bucket_regional_domain_name = "static-site-djedworks-com.s3.us-east-2.amazonaws.com"
    s3_bucket_default_root_object  = "index.html"
    s3_origin_id                   = "S3-Static-Website"
    price_class                    = "PriceClass_100"
    domain_name                    = "djedworks.com"
    r53_cert_arn                   = "arn:aws:acm:us-east-1:076479453187:certificate/00000000-0000-0000-0000-000000000000"
    oac_name                       = "djedworks-com-oac"
    oac_description                = "OAC for djedworks.com S3 and CloudFront"
    cache_policy_name              = "djedworks-com-compressed"
    response_headers_policy_name   = "djedworks-com-security-headers"
    distribution_comment           = "Distribution for djedworks.com static s3 site"
    server_header_value            = "djedworks"
    hsts_max_age_sec               = 300
    hsts_include_subdomains        = false
    hsts_preload                   = false
    viewer_request_function_arn    = "arn:aws:cloudfront::076479453187:function/djedworks-com-viewer-request"
  }

  assert {
    condition = (
      one(aws_cloudfront_response_headers_policy.security_headers.security_headers_config[0].strict_transport_security).access_control_max_age_sec == 300 &&
      one(aws_cloudfront_response_headers_policy.security_headers.security_headers_config[0].strict_transport_security).include_subdomains == false &&
      one(aws_cloudfront_response_headers_policy.security_headers.security_headers_config[0].strict_transport_security).preload == false
    )
    error_message = "HSTS: max-age 300, no includeSubDomains, no preload"
  }

  assert {
    condition     = one(aws_cloudfront_response_headers_policy.security_headers.custom_headers_config[0].items).value == "djedworks"
    error_message = "Server header djedworks"
  }

  assert {
    condition     = toset(aws_cloudfront_distribution.s3_distribution.aliases) == toset(["djedworks.com", "www.djedworks.com"])
    error_message = "aliases are the apex and www"
  }

  assert {
    condition     = one(aws_cloudfront_distribution.s3_distribution.default_cache_behavior[0].function_association).event_type == "viewer-request"
    error_message = "viewer-request function is associated"
  }

  assert {
    condition     = aws_cloudfront_cache_policy.site.name == "djedworks-com-compressed" && aws_cloudfront_origin_access_control.oac.name == "djedworks-com-oac" && aws_cloudfront_response_headers_policy.security_headers.name == "djedworks-com-security-headers"
    error_message = "account-wide names are djedworks-specific"
  }
}

# The defaults must stay today's inkhk3.org values, with no function.
run "module_defaults_unchanged" {
  command = plan

  module {
    source = "../modules/cloudfront"
  }

  variables {
    s3_bucket_regional_domain_name = "static-site-inkhk3-org.s3.us-east-2.amazonaws.com"
    s3_bucket_default_root_object  = "index.html"
    s3_origin_id                   = "S3-Static-Website"
    price_class                    = "PriceClass_100"
    domain_name                    = "inkhk3.org"
    r53_cert_arn                   = "arn:aws:acm:us-east-1:076479453187:certificate/00000000-0000-0000-0000-000000000001"
    oac_name                       = "inkhk3-org-oac"
  }

  assert {
    condition = (
      one(aws_cloudfront_response_headers_policy.security_headers.security_headers_config[0].strict_transport_security).access_control_max_age_sec == 31536000 &&
      one(aws_cloudfront_response_headers_policy.security_headers.security_headers_config[0].strict_transport_security).include_subdomains == true &&
      one(aws_cloudfront_response_headers_policy.security_headers.security_headers_config[0].strict_transport_security).preload == true &&
      one(aws_cloudfront_response_headers_policy.security_headers.custom_headers_config[0].items).value == "inkhk3" &&
      aws_cloudfront_response_headers_policy.security_headers.name == "Security-Headers-Policy" &&
      aws_cloudfront_cache_policy.site.name == "inkhk3-org-compressed" &&
      aws_cloudfront_origin_access_control.oac.description == "Policy for inkhk3.org S3+Cloudfront" &&
      aws_cloudfront_distribution.s3_distribution.comment == "Distribution for inkhk3.org static s3 site" &&
      length(aws_cloudfront_distribution.s3_distribution.default_cache_behavior[0].function_association) == 0
    )
    error_message = "module defaults must equal today's inkhk3.org values"
  }
}
