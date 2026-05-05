variable "aws_region"   { default = "us-east-1" }
variable "environment"  { default = "dev" }
variable "project_name" { default = "eks-lab" }

variable "vpc_cidr"            { default = "10.0.0.0/16" }
variable "private_subnet_cidrs"{ default = ["10.0.1.0/24", "10.0.2.0/24"] }
variable "public_subnet_cidrs" { default = ["10.0.11.0/24", "10.0.12.0/24"] }

variable "cluster_version"     { default = "1.30" }
variable "node_group_instance_types" { default = ["t3.medium"] }
variable "node_min_size"        { default = 1 }
variable "node_max_size"        { default = 4 }
variable "node_desired_size"    { default = 2 }

variable "app_image"           { default = "nginx:latest" }
variable "app_replicas"        { default = 2 }
