
# Temporary experiment: Pritunl routed client CIDR through AWS Transit Gateway.
# Lives in the EXISTING terraform/network root and state.
# With both flags false, this file creates no resources.

variable "enable_tgw_test" {
  description = "Create TGW, VPC attachments, and an isolated TGW attachment subnet in each VPC."
  type        = bool
  default     = false
}

variable "route_dev_via_tgw" {
  description = "Switch the existing Common/Dev routes from PCX to TGW and add the Dev return path for the VPN client CIDR."
  type        = bool
  default     = false
}

locals {
  vpn_client_cidr = "10.250.100.0/24"
}

# Pritunl is the existing lab-pritunl-ec2 instance, NOT a new EC2.
data "aws_instance" "pritunl_tgw" {
  count = var.enable_tgw_test ? 1 : 0

  filter {
    name   = "tag:Name"
    values = ["lab-pritunl-ec2"]
  }
}

resource "aws_ec2_transit_gateway" "lab" {
  count = var.enable_tgw_test ? 1 : 0

  description                     = "Temporary aws-lab Pritunl no-NAT experiment"
  default_route_table_association = "enable"
  default_route_table_propagation = "enable"
  dns_support                     = "enable"

  tags = {
    Name = "lab-pritunl-tgw-test"
  }
}

# Dedicated TGW subnets: TGW and VPN appliance must NOT share a subnet.
resource "aws_subnet" "common_tgw" {
  count = var.enable_tgw_test ? 1 : 0

  vpc_id            = aws_vpc.common.id
  cidr_block        = "10.10.2.0/28"
  availability_zone = "eu-central-1a"

  tags = {
    Name = "lab-common-tgw"
  }
}

resource "aws_subnet" "dev_tgw" {
  count = var.enable_tgw_test ? 1 : 0

  vpc_id            = aws_vpc.dev.id
  cidr_block        = "10.20.2.0/28"
  availability_zone = "eu-central-1a"

  tags = {
    Name = "lab-dev-tgw"
  }
}

resource "aws_route_table" "common_tgw" {
  count = var.enable_tgw_test ? 1 : 0

  vpc_id = aws_vpc.common.id

  tags = {
    Name = "lab-common-tgw-rt"
  }
}

# Return packets delivered by TGW to its Common attachment must reach Pritunl ENI.
resource "aws_route" "tgw_subnet_to_vpn_clients" {
  count = var.enable_tgw_test ? 1 : 0

  route_table_id         = aws_route_table.common_tgw[0].id
  destination_cidr_block = local.vpn_client_cidr
  network_interface_id   = data.aws_instance.pritunl_tgw[0].network_interface_id
}

resource "aws_route_table_association" "common_tgw" {
  count = var.enable_tgw_test ? 1 : 0

  subnet_id      = aws_subnet.common_tgw[0].id
  route_table_id = aws_route_table.common_tgw[0].id
}

resource "aws_ec2_transit_gateway_vpc_attachment" "common" {
  count = var.enable_tgw_test ? 1 : 0

  transit_gateway_id = aws_ec2_transit_gateway.lab[0].id
  vpc_id             = aws_vpc.common.id
  subnet_ids         = [aws_subnet.common_tgw[0].id]
  dns_support        = "enable"

  tags = {
    Name = "lab-tgw-common"
  }
}

resource "aws_ec2_transit_gateway_vpc_attachment" "dev" {
  count = var.enable_tgw_test ? 1 : 0

  transit_gateway_id = aws_ec2_transit_gateway.lab[0].id
  vpc_id             = aws_vpc.dev.id
  subnet_ids         = [aws_subnet.dev_tgw[0].id]
  dns_support        = "enable"

  tags = {
    Name = "lab-tgw-dev"
  }
}

# VPC CIDRs propagate automatically. VPN pool is outside Common VPC CIDR,
# therefore it needs an explicit TGW static route to the Common attachment.
resource "aws_ec2_transit_gateway_route" "vpn_clients_to_common" {
  count = var.enable_tgw_test ? 1 : 0

  destination_cidr_block         = local.vpn_client_cidr
  transit_gateway_route_table_id = aws_ec2_transit_gateway.lab[0].association_default_route_table_id
  transit_gateway_attachment_id  = aws_ec2_transit_gateway_vpc_attachment.common[0].id
}

# On Dev EC2 subnet, return traffic to VPN clients is sent into TGW.
# Separate from existing 10.10/16 route; no duplicate destination.
resource "aws_route" "dev_to_vpn_clients_tgw" {
  count = var.route_dev_via_tgw ? 1 : 0

  route_table_id         = aws_route_table.dev_private.id
  destination_cidr_block = local.vpn_client_cidr
  transit_gateway_id     = aws_ec2_transit_gateway.lab[0].id

  depends_on = [aws_ec2_transit_gateway_vpc_attachment.dev]
}

# Test service only. Keep the scope as small as possible.
resource "aws_vpc_security_group_ingress_rule" "dev_http_from_vpn_clients" {
  count = var.route_dev_via_tgw ? 1 : 0

  security_group_id = aws_security_group.dev_test.id
  cidr_ipv4         = local.vpn_client_cidr
  ip_protocol       = "tcp"
  from_port         = 8080
  to_port           = 8080
  description       = "Temporary routed VPN pool via Transit Gateway"
}

# Existing Pritunl SG egress was scoped to SG reference over peering.
# Add an explicit CIDR egress rule so the TGW experiment is not blocked.
resource "aws_vpc_security_group_egress_rule" "pritunl_http_to_dev_tgw" {
  count = var.route_dev_via_tgw ? 1 : 0

  security_group_id = aws_security_group.common_test.id
  cidr_ipv4         = "10.20.1.142/32"
  ip_protocol       = "tcp"
  from_port         = 8080
  to_port           = 8080
  description       = "Temporary HTTP probe over Transit Gateway"
}

output "lab_tgw_id" {
  value = var.enable_tgw_test ? aws_ec2_transit_gateway.lab[0].id : null
}

output "lab_tgw_route_table_id" {
  value = var.enable_tgw_test ? aws_ec2_transit_gateway.lab[0].association_default_route_table_id : null
}
