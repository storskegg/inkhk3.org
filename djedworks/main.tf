# The djedworks.com site: its own state, bucket, distribution and certificate. The zone already exists and is only
# read. The inkhk3.org root is untouched; both reuse ../modules.
locals {
  domain_name         = "djedworks.com"
  s3_bucket_name      = "static-site-djedworks-com"
  default_root_object = "index.html"
  origin_id           = "S3-Static-Website"
  price_class         = "PriceClass_100"
}

module "s3" {
  source              = "../modules/S3"
  bucket_name         = local.s3_bucket_name
  cloudfront_arn      = module.cloudfront.distribution_arn
  default_root_object = local.default_root_object
}

module "cloudfront" {
  source = "../modules/cloudfront"

  s3_bucket_regional_domain_name = module.s3.bucket_regional_domain_name
  s3_bucket_default_root_object  = local.default_root_object
  s3_origin_id                   = local.origin_id
  price_class                    = local.price_class
  domain_name                    = local.domain_name
  r53_cert_arn                   = module.route53.cert_arn

  # Names that are unique account-wide.
  oac_name                     = "djedworks-com-oac"
  oac_description              = "OAC for djedworks.com S3 and CloudFront"
  cache_policy_name            = "djedworks-com-compressed"
  response_headers_policy_name = "djedworks-com-security-headers"
  distribution_comment         = "Distribution for djedworks.com static s3 site"
  server_header_value          = "djedworks"

  # HSTS: short while the site is new. Raising max_age cannot be undone for visitors who saw it.
  # No includeSubDomains until every host under the domain has a certificate; no preload.
  hsts_max_age_sec        = var.hsts_max_age_sec
  hsts_include_subdomains = false
  hsts_preload            = false

  viewer_request_function_arn = aws_cloudfront_function.viewer_request.arn
}

module "route53" {
  source                 = "../modules/route53"
  domain_name            = local.domain_name
  cloudfront_domain_name = module.cloudfront.domain_name
  cloudfront_zone_id     = module.cloudfront.zone_id

  # Apex and www only; no wildcard (the accounts hosts have their own certificates).
  certificate_sans    = ["www.${local.domain_name}"]
  enable_ipv6_aliases = true

  # Only Amazon may issue for the apex, and nobody may issue a wildcard. Subzones carry their own CAA.
  caa_records = [
    "0 issue \"amazon.com\"",
    "0 issuewild \";\"",
  ]

  providers = {
    aws     = aws
    aws.acm = aws.acm
  }
}

# www -> apex 302 (see functions/viewer-request.js). 302 with no-store until the move has settled.
resource "aws_cloudfront_function" "viewer_request" {
  name    = "djedworks-com-viewer-request"
  runtime = "cloudfront-js-2.0"
  comment = "www to apex redirect for djedworks.com"
  publish = true
  code    = file("${path.module}/functions/viewer-request.js")
}
