# 301 redirects from inkhk3.org's five legal addresses to djedworks.com (DJE-310).
resource "aws_cloudfront_function" "legal_redirect" {
  name    = "inkhk3-org-legal-redirect"
  runtime = "cloudfront-js-2.0"
  comment = "301 /terms /privacy /cookies /refunds /legal to djedworks.com"
  publish = true
  code    = file("${path.module}/functions/legal-redirect.js")
}
