provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "Cloud Network Infrastructure"
      Environment = "student-project"
      ManagedBy   = "Terraform"
    }
  }
}