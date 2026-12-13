# Extra subnet guard for the reserved management network. Workload subnets
# keep their existing ACL and are segmented by their stateful security groups.
resource "aws_network_acl" "management" {
  vpc_id = aws_vpc.main.id

  ingress {
    rule_no    = 100
    protocol   = "-1"
    action     = "allow"
    cidr_block = aws_vpc.main.cidr_block
    from_port  = 0
    to_port    = 0
  }

  egress {
    rule_no    = 100
    protocol   = "-1"
    action     = "allow"
    cidr_block = aws_vpc.main.cidr_block
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name = "Management-VPC-Only-ACL"
    Tier = "Management"
  }
}

resource "aws_network_acl_association" "management_a" {
  network_acl_id = aws_network_acl.management.id
  subnet_id      = aws_subnet.management_a.id
}

resource "aws_network_acl_association" "management_b" {
  network_acl_id = aws_network_acl.management.id
  subnet_id      = aws_subnet.management_b.id
}
