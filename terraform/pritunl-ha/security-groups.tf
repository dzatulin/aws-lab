resource "aws_security_group" "ha" {
  for_each = toset(["vpn", "db"])
  name     = "pritunl-ha-${each.key}"
  vpc_id   = data.aws_vpc.common.id
}

resource "aws_vpc_security_group_ingress_rule" "openvpn" {
  security_group_id = aws_security_group.ha["vpn"].id
  description       = "OpenVPN clients over IPv4"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "udp"
  from_port         = local.vpn_port
  to_port           = local.vpn_port
}

resource "aws_vpc_security_group_ingress_rule" "mongo" {
  security_group_id            = aws_security_group.ha["db"].id
  referenced_security_group_id = aws_security_group.ha["vpn"].id
  ip_protocol                  = "tcp"
  from_port                    = 27017
  to_port                      = 27017
}

resource "aws_vpc_security_group_egress_rule" "mongo" {
  security_group_id            = aws_security_group.ha["vpn"].id
  referenced_security_group_id = aws_security_group.ha["db"].id
  ip_protocol                  = "tcp"
  from_port                    = 27017
  to_port                      = 27017
}

resource "aws_vpc_security_group_egress_rule" "https" {
  for_each          = aws_security_group.ha
  security_group_id = each.value.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_egress_rule" "mirrors" {
  for_each          = var.bootstrap_http ? aws_security_group.ha : {}
  security_group_id = each.value.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}
