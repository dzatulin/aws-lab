locals {
  hosts = var.enable_host2 ? ["host1", "host2"] : ["host1"]
  nodes = toset(concat(["db"], local.hosts))
  subnet_ids = {
    db    = aws_subnet.db.id
    host1 = data.aws_subnet.common_public.id
    host2 = one(aws_subnet.second[*].id)
  }
  # Preserve the exact cloud-init payload on the running nodes.
  user_data = {
    for node in local.nodes : node => join("\n", [
      templatefile("${path.module}/templates/base.sh.tftpl", { host2 = node == "host2" }),
      node == "db" ? file("${path.module}/templates/mongodb.sh") : templatefile("${path.module}/templates/pritunl.sh.tftpl", {
        host2 = node == "host2"
      })
    ])
  }
}

resource "aws_instance" "node" {
  for_each                    = local.nodes
  ami                         = "ami-0b35e6b21d85b0b4e"
  instance_type               = "t3.small"
  subnet_id                   = local.subnet_ids[each.key]
  private_ip                  = each.key == "db" ? "10.10.31.10" : null
  associate_public_ip_address = each.key != "db"
  source_dest_check           = each.key == "db"
  iam_instance_profile        = aws_iam_instance_profile.node[each.key].name
  vpc_security_group_ids      = [aws_security_group.ha[each.key == "db" ? "db" : "vpn"].id]

  metadata_options {
    http_tokens = "required"
  }

  root_block_device {
    encrypted   = true
    volume_size = 16
    volume_type = "gp3"
  }
  tags      = { Name = "pritunl-ha-${each.key}" }
  user_data = local.user_data[each.key]

  lifecycle {
    prevent_destroy = true
  }

  depends_on = [
    aws_route_table_association.db,
    aws_route_table_association.second,
    aws_iam_role_policy.node,
    aws_vpc_security_group_egress_rule.https,
    aws_vpc_security_group_ingress_rule.mongo,
    aws_vpc_security_group_egress_rule.mongo,
    aws_vpc_security_group_egress_rule.mirrors,
  ]
}
