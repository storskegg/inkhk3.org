# The user's Proton mail records for djedworks.com, with the values as live on 2026-12-04.
# Never change these values here without the user. They are imported, not created: the first apply must show
# "6 to import, 0 to add/change/destroy" for them. NS/SOA and the app./app.staging. delegations (ACCT, S1) are
# not managed here. The deploy role cannot write MX/TXT, so later plans as that role need these unchanged.

locals {
  mail_zone_id = module.route53.zone_id
}

resource "aws_route53_record" "mail_txt" {
  zone_id = local.mail_zone_id
  name    = "djedworks.com"
  type    = "TXT"
  ttl     = 300
  records = [
    "v=spf1 include:_spf.protonmail.ch ~all",
    "protonmail-verification=a88349c7b5d4a9e8aaa8128856d814681d72a67e",
  ]

  lifecycle {
    prevent_destroy = true
  }
}

import {
  to = aws_route53_record.mail_txt
  id = "Z01311483TV1YAKLL9B3O_djedworks.com_TXT"
}

resource "aws_route53_record" "mail_mx" {
  zone_id = local.mail_zone_id
  name    = "djedworks.com"
  type    = "MX"
  ttl     = 300
  records = [
    "10 mail.protonmail.ch",
    "20 mailsec.protonmail.ch",
  ]

  lifecycle {
    prevent_destroy = true
  }
}

import {
  to = aws_route53_record.mail_mx
  id = "Z01311483TV1YAKLL9B3O_djedworks.com_MX"
}

resource "aws_route53_record" "mail_dkim1" {
  zone_id = local.mail_zone_id
  name    = "protonmail._domainkey.djedworks.com"
  type    = "CNAME"
  ttl     = 300
  records = [
    "protonmail.domainkey.dt47ggsszzh7srdc6qlntlb37xc3gyzzklv7mapmbdjp3w2hachaa.domains.proton.ch.",
  ]

  lifecycle {
    prevent_destroy = true
  }
}

import {
  to = aws_route53_record.mail_dkim1
  id = "Z01311483TV1YAKLL9B3O_protonmail._domainkey.djedworks.com_CNAME"
}

resource "aws_route53_record" "mail_dkim2" {
  zone_id = local.mail_zone_id
  name    = "protonmail2._domainkey.djedworks.com"
  type    = "CNAME"
  ttl     = 300
  records = [
    "protonmail2.domainkey.dt47ggsszzh7srdc6qlntlb37xc3gyzzklv7mapmbdjp3w2hachaa.domains.proton.ch.",
  ]

  lifecycle {
    prevent_destroy = true
  }
}

import {
  to = aws_route53_record.mail_dkim2
  id = "Z01311483TV1YAKLL9B3O_protonmail2._domainkey.djedworks.com_CNAME"
}

resource "aws_route53_record" "mail_dkim3" {
  zone_id = local.mail_zone_id
  name    = "protonmail3._domainkey.djedworks.com"
  type    = "CNAME"
  ttl     = 300
  records = [
    "protonmail3.domainkey.dt47ggsszzh7srdc6qlntlb37xc3gyzzklv7mapmbdjp3w2hachaa.domains.proton.ch.",
  ]

  lifecycle {
    prevent_destroy = true
  }
}

import {
  to = aws_route53_record.mail_dkim3
  id = "Z01311483TV1YAKLL9B3O_protonmail3._domainkey.djedworks.com_CNAME"
}

resource "aws_route53_record" "mail_dmarc" {
  zone_id = local.mail_zone_id
  name    = "_dmarc.djedworks.com"
  type    = "TXT"
  ttl     = 300
  records = [
    "v=DMARC1; p=quarantine",
  ]

  lifecycle {
    prevent_destroy = true
  }
}

import {
  to = aws_route53_record.mail_dmarc
  id = "Z01311483TV1YAKLL9B3O__dmarc.djedworks.com_TXT"
}
