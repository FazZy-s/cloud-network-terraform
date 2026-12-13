# Optional: an internet-facing ALB incurs Learner Lab charges.
resource "aws_lb" "web" {
  count              = var.enable_public_alb ? 1 : 0
  name               = "cloud-network-web-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = [aws_subnet.public_a.id, aws_subnet.public_b.id]
}

resource "aws_lb_target_group" "web" {
  count       = var.enable_public_alb ? 1 : 0
  name        = "cloud-network-web-tg"
  port        = 80
  protocol    = "HTTP"
  target_type = "instance"
  vpc_id      = aws_vpc.main.id

  health_check {
    path    = "/"
    matcher = "200-399"
  }
}

resource "aws_lb_target_group_attachment" "web_a" {
  count            = var.enable_public_alb ? 1 : 0
  target_group_arn = aws_lb_target_group.web[0].arn
  target_id        = aws_instance.web_a.id
  port             = 80
}

resource "aws_lb_target_group_attachment" "web_b" {
  count            = var.enable_public_alb ? 1 : 0
  target_group_arn = aws_lb_target_group.web[0].arn
  target_id        = aws_instance.web_b.id
  port             = 80
}

resource "aws_lb_listener" "http" {
  count             = var.enable_public_alb ? 1 : 0
  load_balancer_arn = aws_lb.web[0].arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.web[0].arn
  }
}

variable "enable_public_alb" {
  description = "Create the billable public HTTP ALB for the demo. Off by default."
  type        = bool
  default     = false
}

output "web_alb_url" {
  description = "Public HTTP demo URL, only when the ALB is enabled."
  value       = var.enable_public_alb ? "http://${aws_lb.web[0].dns_name}" : null
}
