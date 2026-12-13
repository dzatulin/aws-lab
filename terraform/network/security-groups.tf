resource "aws_security_group" "common_test" {
  name        = "lab-common-test"
  description = "Common VPC connectivity test"
  vpc_id      = aws_vpc.common.id

  tags = {
    Name = "lab-common-test"
  }
}

resource "aws_vpc_security_group_egress_rule" "common_https" {
  security_group_id = aws_security_group.common_test.id

  cidr_ipv4   = "0.0.0.0/0"
  ip_protocol = "tcp"
  from_port   = 443
  to_port     = 443
}

resource "aws_vpc_security_group_egress_rule" "common_http" {
  security_group_id = aws_security_group.common_test.id

  description = "HTTP access to package repositories"

  cidr_ipv4   = "0.0.0.0/0"
  ip_protocol = "tcp"
  from_port   = 80
  to_port     = 80
}

resource "aws_vpc_security_group_ingress_rule" "pritunl_openvpn" {
  security_group_id = aws_security_group.common_test.id

  description = "Public OpenVPN listener; authentication is enforced by Pritunl"
  ip_protocol = "udp"
  from_port   = 19649
  to_port     = 19649

  cidr_ipv4 = "0.0.0.0/0"
}
