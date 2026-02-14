#############################################################
# Terraform Settings
#############################################################

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.31"
    }
  }
}

#############################################################
# Provider
#############################################################

provider "aws" {
  profile = "default"
  region  = "us-east-1"
}

#############################################################
# Variables
#############################################################

variable "instance_type" {
  description = "EC2 Instance Type"
  type        = string
  default     = "t2.micro"
}

#############################################################
# Get Latest Amazon Linux 2 AMI
#############################################################

data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

#############################################################
# Security Group
#############################################################

resource "aws_security_group" "ec2_sg" {
  name        = "terraform-ec2-sg"
  description = "Allow SSH and HTTP"

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "Terraform-EC2-SG"
  }
}

#############################################################
# EC2 Instance
#############################################################

resource "aws_instance" "ec2demo" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = var.instance_type
  vpc_security_group_ids = [aws_security_group.ec2_sg.id]

  user_data = <<-EOF
              #!/bin/bash
              yum install httpd -y
              systemctl start httpd
              systemctl enable httpd
              echo "<h1>Deployed using Terraform</h1>" > /var/www/html/index.html
              EOF

  tags = {
    Name = "Terraform-EC2-Demo"
  }
}

#############################################################
# Outputs
#############################################################

output "ec2_public_ip" {
  description = "Public IP of EC2"
  value       = aws_instance.ec2demo.public_ip
}
