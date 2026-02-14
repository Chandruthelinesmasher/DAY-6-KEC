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
  region = "us-east-1"
}

#############################################################
# Variables
#############################################################

variable "project_name" {
  default = "terraform-demo"
}

variable "instance_type" {
  default = "t2.micro"
}

#############################################################
# Random ID (for unique S3 bucket name)
#############################################################

resource "random_id" "rand" {
  byte_length = 4
}

#############################################################
# S3 Bucket (Remote State Demo)
#############################################################

resource "aws_s3_bucket" "tf_state" {
  bucket = "${var.project_name}-${random_id.rand.hex}"

  tags = {
    Name = "Terraform State Bucket"
  }
}

resource "aws_s3_bucket_versioning" "versioning" {
  bucket = aws_s3_bucket.tf_state.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "encryption" {
  bucket = aws_s3_bucket.tf_state.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

#############################################################
# DynamoDB Table (State Locking)
#############################################################

resource "aws_dynamodb_table" "tf_lock" {
  name         = "${var.project_name}-lock-table"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "LockID"

  attribute {
    name = "LockID"
    type = "S"
  }
}

#############################################################
# Get Latest Amazon Linux AMI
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
  name        = "${var.project_name}-sg"
  description = "Allow HTTP and SSH"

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
}

#############################################################
# EC2 Instance
#############################################################

resource "aws_instance" "ec2demo" {
  ami           = data.aws_ami.amazon_linux.id
  instance_type = var.instance_type
  security_groups = [aws_security_group.ec2_sg.name]

  user_data = <<-EOF
              #!/bin/bash
              yum install httpd -y
              systemctl start httpd
              systemctl enable httpd
              echo "<h1>Terraform Deployed This Server</h1>" > /var/www/html/index.html
              EOF

  tags = {
    Name = "Terraform-EC2-Demo"
  }
}

#############################################################
# Outputs
#############################################################

output "ec2_public_ip" {
  value = aws_instance.ec2demo.public_ip
}

output "s3_bucket_name" {
  value = aws_s3_bucket.tf_state.bucket
}

output "dynamodb_table_name" {
  value = aws_dynamodb_table.tf_lock.name
}
