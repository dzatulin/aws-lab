locals {
  vpn_port = 19649
}

resource "pritunl_server" "ha" {
  name             = "aws-lab-ha-vpn"
  network          = "10.250.100.0/24"
  port             = local.vpn_port
  protocol         = "udp"
  hash             = "sha256"
  inter_client     = false
  network_mode     = "tunnel"
  restrict_routes  = true
  organization_ids = [pritunl_organization.ha.id]
  host_ids         = [var.pritunl_host1_id]
  status           = "online"

  # The legacy instance still owns the Common return route for this client pool.
  # Use SNAT on both paths and leave cloud advertisement disabled on HA.
  route {
    network     = data.aws_vpc.common.cidr_block
    comment     = "CommonVPC"
    nat         = true
    net_gateway = false
  }

  route {
    network     = "10.20.0.0/16"
    comment     = "DevVPC"
    nat         = true
    net_gateway = false
  }
}
