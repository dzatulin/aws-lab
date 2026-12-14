resource "aws_eip" "nat" { domain = "vpc" }

resource "aws_eip" "host" {
  for_each = toset(local.hosts)
  domain   = "vpc"
  instance = aws_instance.node[each.key].id
}
