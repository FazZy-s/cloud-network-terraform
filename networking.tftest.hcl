# All runs are mock-provider plans; they do not call AWS.
mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = { names = ["us-east-1a", "us-east-1b"] }
  }
}

variables {
  admin_cidr = "192.0.2.10/32"
}

run "default_keeps_alb_off_and_limits_nat_ingress" {
  command = plan

  assert {
    condition     = length(aws_lb.web) == 0 && length(aws_lb_listener.http) == 0 && length(aws_lb_target_group.web) == 0 && length(aws_lb_target_group_attachment.web_a) == 0 && length(aws_lb_target_group_attachment.web_b) == 0
    error_message = "The default plan must not create load balancing resources."
  }

  assert {
    condition     = length(aws_network_acl.management.ingress) == 1 && length(aws_network_acl.management.egress) == 1 && one(aws_network_acl.management.ingress).cidr_block == "10.0.0.0/16" && one(aws_network_acl.management.egress).cidr_block == "10.0.0.0/16"
    error_message = "Management ACL must accept only VPC IPv4 in both directions."
  }


  assert {
    condition     = aws_instance.bastion.source_dest_check == false && aws_route.app_a_bastion.network_interface_id == "eni-0202f791588937d84" && aws_route.app_b_bastion.network_interface_id == "eni-0202f791588937d84" && aws_route.database_a_bastion.network_interface_id == "eni-0202f791588937d84" && aws_route.database_b_bastion.network_interface_id == "eni-0202f791588937d84"
    error_message = "The existing NAT route target and source/destination check must stay unchanged."
  }

  assert {
    condition = length(aws_security_group.management.ingress) == 3 && alltrue([
      for rule in aws_security_group.management.ingress :
      rule.protocol == "tcp" && rule.from_port == rule.to_port && (
        rule.from_port == 22 ? toset(rule.cidr_blocks) == toset(["192.0.2.10/32"]) :
        contains([80, 443], rule.from_port) && toset(rule.cidr_blocks) == toset(["10.0.11.0/24", "10.0.12.0/24", "10.0.21.0/24", "10.0.22.0/24"])
      )
    ])
    error_message = "SSH must be admin-only, and NAT must accept only HTTP/HTTPS from the four routed private subnets."
  }
}

run "optional_alb_attaches_both_web_servers" {
  command = plan

  variables {
    enable_public_alb = true
  }

  assert {
    condition     = length(aws_lb.web) == 1 && aws_lb.web[0].internal == false && aws_lb.web[0].load_balancer_type == "application" && aws_lb_listener.http[0].port == 80 && aws_lb_target_group.web[0].port == 80 && length(aws_lb_target_group_attachment.web_a) == 1 && length(aws_lb_target_group_attachment.web_b) == 1
    error_message = "The optional HTTP ALB must include a listener and both WebServer attachments."
  }
}
