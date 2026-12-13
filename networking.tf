
data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "cloud-network-igw"
  }
}

# =========================
# PUBLIC SUBNETS
# =========================

resource "aws_subnet" "public_a" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true

  tags = {
    Name = "Public-Subnet-A"
    Tier = "Public"
  }
}

resource "aws_subnet" "public_b" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = data.aws_availability_zones.available.names[1]
  map_public_ip_on_launch = true

  tags = {
    Name = "Public-Subnet-B"
    Tier = "Public"
  }
}

# =========================
# APPLICATION SUBNETS
# =========================

resource "aws_subnet" "app_a" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.11.0/24"
  availability_zone = data.aws_availability_zones.available.names[0]

  tags = {
    Name = "App-Subnet-A"
    Tier = "Application"
  }
}

resource "aws_subnet" "app_b" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.12.0/24"
  availability_zone = data.aws_availability_zones.available.names[1]

  tags = {
    Name = "App-Subnet-B"
    Tier = "Application"
  }
}

# =========================
# DATABASE SUBNETS
# =========================

resource "aws_subnet" "database_a" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.21.0/24"
  availability_zone = data.aws_availability_zones.available.names[0]

  tags = {
    Name = "Database-Subnet-A"
    Tier = "Database"
  }
}

resource "aws_subnet" "database_b" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.22.0/24"
  availability_zone = data.aws_availability_zones.available.names[1]

  tags = {
    Name = "Database-Subnet-B"
    Tier = "Database"
  }
}

# =========================
# MANAGEMENT SUBNETS
# =========================

resource "aws_subnet" "management_a" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.31.0/24"
  availability_zone = data.aws_availability_zones.available.names[0]

  tags = {
    Name = "Management-Subnet-A"
    Tier = "Management"
  }
}

resource "aws_subnet" "management_b" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.32.0/24"
  availability_zone = data.aws_availability_zones.available.names[1]

  tags = {
    Name = "Management-Subnet-B"
    Tier = "Management"
  }
}

# =========================
# PUBLIC ROUTE TABLE
# =========================

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "Public-Route-Table"
  }
}

resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.main.id
}

resource "aws_route_table_association" "public_a" {
  subnet_id      = aws_subnet.public_a.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "public_b" {
  subnet_id      = aws_subnet.public_b.id
  route_table_id = aws_route_table.public.id
}

# =========================
# APPLICATION ROUTE TABLES
# =========================

resource "aws_route_table" "app_a" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "App-Route-Table-A"
  }
}

resource "aws_route_table" "app_b" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "App-Route-Table-B"
  }
}

resource "aws_route" "app_a_bastion" {
  route_table_id         = aws_route_table.app_a.id
  destination_cidr_block = "0.0.0.0/0"
  network_interface_id   = "eni-0202f791588937d84"
}

resource "aws_route" "app_b_bastion" {
  route_table_id         = aws_route_table.app_b.id
  destination_cidr_block = "0.0.0.0/0"
  network_interface_id   = "eni-0202f791588937d84"
}

resource "aws_route_table_association" "app_a" {
  subnet_id      = aws_subnet.app_a.id
  route_table_id = aws_route_table.app_a.id
}

resource "aws_route_table_association" "app_b" {
  subnet_id      = aws_subnet.app_b.id
  route_table_id = aws_route_table.app_b.id
}

# =========================
# DATABASE ROUTE TABLES
# =========================

resource "aws_route_table" "database_a" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "Database-Route-Table-A"
  }
}

resource "aws_route_table" "database_b" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "Database-Route-Table-B"
  }
}

resource "aws_route" "database_a_bastion" {
  route_table_id         = aws_route_table.database_a.id
  destination_cidr_block = "0.0.0.0/0"
  network_interface_id   = "eni-0202f791588937d84"
}

resource "aws_route" "database_b_bastion" {
  route_table_id         = aws_route_table.database_b.id
  destination_cidr_block = "0.0.0.0/0"
  network_interface_id   = "eni-0202f791588937d84"
}

resource "aws_route_table_association" "database_a" {
  subnet_id      = aws_subnet.database_a.id
  route_table_id = aws_route_table.database_a.id
}

resource "aws_route_table_association" "database_b" {
  subnet_id      = aws_subnet.database_b.id
  route_table_id = aws_route_table.database_b.id
}

# =========================
# MANAGEMENT ROUTE TABLES
# =========================

resource "aws_route_table" "management_a" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "Management-Route-Table-A"
  }
}

resource "aws_route_table" "management_b" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "Management-Route-Table-B"
  }
}

resource "aws_route_table_association" "management_a" {
  subnet_id      = aws_subnet.management_a.id
  route_table_id = aws_route_table.management_a.id
}

resource "aws_route_table_association" "management_b" {
  subnet_id      = aws_subnet.management_b.id
  route_table_id = aws_route_table.management_b.id
}
