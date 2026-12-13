
# =========================
# SSH KEY PAIR
# =========================

resource "aws_key_pair" "academy" {
  key_name   = "cloud-network-academy-key"
  public_key = file(pathexpand("~/.ssh/academy-project.pub"))

  tags = {
    Name = "cloud-network-academy-key"
  }

  lifecycle {
    ignore_changes = [public_key]
  }
}
# =========================
# WEB SERVER A
# =========================

resource "aws_instance" "web_a" {
  ami                         = "ami-0c230065b91270bc6"
  instance_type               = "t2.micro"
  subnet_id                   = aws_subnet.public_a.id
  vpc_security_group_ids      = [aws_security_group.web.id]
  key_name                    = aws_key_pair.academy.key_name
  associate_public_ip_address = true

  metadata_options {
    http_tokens = "required"
  }

  tags = {
    Name = "WebServer-A"
    Tier = "Web"
  }
}

# =========================
# WEB SERVER B
# =========================

resource "aws_instance" "web_b" {
  ami                         = "ami-0c230065b91270bc6"
  instance_type               = "t2.micro"
  subnet_id                   = aws_subnet.public_b.id
  vpc_security_group_ids      = [aws_security_group.web.id]
  key_name                    = aws_key_pair.academy.key_name
  associate_public_ip_address = true

  metadata_options {
    http_tokens = "required"
  }

  tags = {
    Name = "WebServer-B"
    Tier = "Web"
  }
}

# =========================
# APPLICATION SERVER A
# =========================

resource "aws_instance" "app_a" {
  ami                         = "ami-0c230065b91270bc6"
  instance_type               = "t2.micro"
  subnet_id                   = aws_subnet.app_a.id
  vpc_security_group_ids      = [aws_security_group.app.id]
  key_name                    = aws_key_pair.academy.key_name
  associate_public_ip_address = false

  metadata_options {
    http_tokens = "required"
  }

  tags = {
    Name = "AppServer-A"
    Tier = "Application"
  }
}

# =========================
# APPLICATION SERVER B
# =========================

resource "aws_instance" "app_b" {
  ami                         = "ami-0c230065b91270bc6"
  instance_type               = "t2.micro"
  subnet_id                   = aws_subnet.app_b.id
  vpc_security_group_ids      = [aws_security_group.app.id]
  key_name                    = aws_key_pair.academy.key_name
  associate_public_ip_address = false

  metadata_options {
    http_tokens = "required"
  }

  tags = {
    Name = "AppServer-B"
    Tier = "Application"
  }
}

# =========================
# DATABASE SERVER
# =========================

resource "aws_instance" "database" {
  ami                         = "ami-0c230065b91270bc6"
  instance_type               = "t2.micro"
  subnet_id                   = aws_subnet.database_a.id
  vpc_security_group_ids      = [aws_security_group.database.id]
  key_name                    = aws_key_pair.academy.key_name
  associate_public_ip_address = false

  metadata_options {
    http_tokens = "required"
  }

  tags = {
    Name = "DatabaseServer-A"
    Tier = "Database"
  }
}

# =========================
# BASTION HOST
# =========================

resource "aws_instance" "bastion" {
  source_dest_check           = false
  ami                         = "ami-0c230065b91270bc6"
  instance_type               = "t2.micro"
  subnet_id                   = aws_subnet.public_a.id
  vpc_security_group_ids      = [aws_security_group.management.id]
  key_name                    = aws_key_pair.academy.key_name
  associate_public_ip_address = true

  metadata_options {
    http_tokens = "required"
  }

  tags = {
    Name = "BastionHost"
    Tier = "Management"
  }
}

# =========================
# OUTPUTS
# =========================

output "web_server_a_public_ip" {
  value = aws_instance.web_a.public_ip
}

output "web_server_b_public_ip" {
  value = aws_instance.web_b.public_ip
}

output "bastion_public_ip" {
  value = aws_instance.bastion.public_ip
}

output "app_server_a_private_ip" {
  value = aws_instance.app_a.private_ip
}

output "app_server_b_private_ip" {
  value = aws_instance.app_b.private_ip
}

output "database_private_ip" {
  value = aws_instance.database.private_ip
}
