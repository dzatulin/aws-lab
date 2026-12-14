resource "aws_nat_gateway" "db" {
  allocation_id = aws_eip.nat.id
  subnet_id     = data.aws_subnet.common_public.id
  tags          = { Name = "ha-db" }
}

resource "aws_route_table" "db" {
  vpc_id = data.aws_vpc.common.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.db.id
  }
}

resource "aws_route_table_association" "db" {
  subnet_id      = aws_subnet.db.id
  route_table_id = aws_route_table.db.id
}

resource "aws_route_table_association" "second" {
  count          = var.enable_host2 ? 1 : 0
  subnet_id      = aws_subnet.second[0].id
  route_table_id = data.aws_route_table.common_public.id
}
