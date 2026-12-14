# Owned by terraform/network. Look up existing objects without reading or writing its state.
data "aws_vpc" "common" {
  cidr_block = "10.10.0.0/16"
  tags = {
    Name    = "pritunl-common"
    Project = "aws-lab"
  }
}

data "aws_subnet" "common_public" {
  vpc_id            = data.aws_vpc.common.id
  cidr_block        = "10.10.1.0/24"
  availability_zone = "eu-central-1a"
  tags              = { Name = "lab-common-public" }
}

data "aws_route_table" "common_public" {
  vpc_id    = data.aws_vpc.common.id
  subnet_id = data.aws_subnet.common_public.id
  tags      = { Name = "lab-common-public-rt" }
}
