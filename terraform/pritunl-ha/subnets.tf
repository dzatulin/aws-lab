resource "aws_subnet" "db" {
  vpc_id            = data.aws_vpc.common.id
  availability_zone = "eu-central-1a"
  cidr_block        = "10.10.31.0/24"
  tags              = { Name = "ha-db" }
}

resource "aws_subnet" "second" {
  count             = var.enable_host2 ? 1 : 0
  vpc_id            = data.aws_vpc.common.id
  availability_zone = "eu-central-1b"
  cidr_block        = "10.10.32.0/24"
  tags              = { Name = "ha-host2-public" }
}
