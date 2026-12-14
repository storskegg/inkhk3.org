resource "aws_cloudfront_distribution" "s3_distribution" {
  origin {
    domain_name              = var.s3_bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.oac.id
    origin_id                = var.s3_origin_id
  }

  enabled             = true
  is_ipv6_enabled     = true
  comment             = var.distribution_comment
  default_root_object = var.s3_bucket_default_root_object

  # this will go inside the aws_cloudfront_distribution.s3_distribution block
  custom_error_response {
    error_code         = 403
    response_code      = 404 # Show a 404, even if S3 returns 403 (due to OAC)
    response_page_path = "/${var.s3_bucket_default_root_object}" # Assuming single page app or index page handles errors
    error_caching_min_ttl = 300
  }

  custom_error_response {
    error_code         = 404
    response_code      = 404
    response_page_path = "/${var.s3_bucket_default_root_object}"
    error_caching_min_ttl = 300
  }

  default_cache_behavior {
    allowed_methods  = ["GET", "HEAD"]
    cached_methods   = ["GET", "HEAD"]
    target_origin_id = var.s3_origin_id

    # CloudFront serves Brotli only through a cache policy, not legacy forwarded_values;
    # the TTLs and cache key match what they were (no query string, no cookies, no headers).
    cache_policy_id        = aws_cloudfront_cache_policy.site.id
    compress               = true
    viewer_protocol_policy = "redirect-to-https"

    response_headers_policy_id = aws_cloudfront_response_headers_policy.security_headers.id

    # Optional viewer-request CloudFront function (none by default).
    dynamic "function_association" {
      for_each = var.viewer_request_function_arn == null ? [] : [var.viewer_request_function_arn]
      content {
        event_type   = "viewer-request"
        function_arn = function_association.value
      }
    }
  }

  price_class = var.price_class

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  # Removed: cloudfront_default_certificate = true
  viewer_certificate {
    acm_certificate_arn      = var.r53_cert_arn
    ssl_support_method       = "sni-only"
    minimum_protocol_version = "TLSv1.2_2021"
  }

  aliases = [
    var.domain_name,
    "www.${var.domain_name}"
  ]
}


# Cache policy with the old TTLs and cache key, plus gzip and Brotli at the edge
resource "aws_cloudfront_cache_policy" "site" {
  name        = var.cache_policy_name
  min_ttl     = 0
  default_ttl = 3600
  max_ttl     = 86400

  parameters_in_cache_key_and_forwarded_to_origin {
    cookies_config {
      cookie_behavior = "none"
    }
    headers_config {
      header_behavior = "none"
    }
    query_strings_config {
      query_string_behavior = "none"
    }
    enable_accept_encoding_gzip   = true
    enable_accept_encoding_brotli = true
  }
}

resource "aws_cloudfront_origin_access_control" "oac" {
  name                              = var.oac_name
  description                       = var.oac_description
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}


# Create a CloudFront Response Headers Policy
resource "aws_cloudfront_response_headers_policy" "security_headers" {
  name    = var.response_headers_policy_name
  comment = "Adds standard security headers to all responses."

  security_headers_config {
    content_security_policy {
      content_security_policy = "default-src 'self'; style-src 'self' 'unsafe-inline'; base-uri 'none'; form-action 'none'; object-src 'none'; frame-ancestors 'none'"
      override                = true
    }

    strict_transport_security {
      access_control_max_age_sec = var.hsts_max_age_sec
      include_subdomains         = var.hsts_include_subdomains
      override                   = true
      preload                    = var.hsts_preload
    }

    xss_protection {
      mode_block   = true
      protection = true
      override   = true
    }

    frame_options {
      frame_option = "DENY"
      override     = true
    }

    content_type_options {
      override = true
    }

    referrer_policy {
      referrer_policy = "strict-origin-when-cross-origin"
      override        = true
    }
  }

  # CloudFront would otherwise send "Server: CloudFront"; override it with a neutral value.
  custom_headers_config {
    items {
      header   = "Server"
      value    = var.server_header_value
      override = true
    }
  }

  # Hide S3 origin details. (X-Amz-Cf-*, Via and X-Amzn-RequestId cannot be removed.)
  remove_headers_config {
    items {
      header = "x-amz-server-side-encryption"
    }
    items {
      header = "x-amz-request-id"
    }
    items {
      header = "x-amz-id-2"
    }
    items {
      header = "x-amz-version-id"
    }
  }
}
