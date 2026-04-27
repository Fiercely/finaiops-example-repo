variable "aws_region" {
  description = "AWS region for all resources"
  type        = string
  default     = "us-east-1"
}

variable "deployment_target" {
  description = "Deployment mode: ecs or ec2"
  type        = string
  default     = "ecs"

  validation {
    condition     = contains(["ecs", "ec2"], var.deployment_target)
    error_message = "deployment_target must be one of: ecs, ec2."
  }
}

variable "project_name" {
  description = "Project identifier used in names and tags"
  type        = string
  default     = "finops-example"
}

variable "environment" {
  description = "Environment tag value"
  type        = string
  default     = "dev"
}

variable "owner" {
  description = "Team or owner responsible for spend"
  type        = string
  default     = "platform"
}

variable "cost_center" {
  description = "Cost center used by FinOps reporting"
  type        = string
  default     = "ENG-001"
}

variable "business_unit" {
  description = "Business unit used for FOCUS-compatible grouping"
  type        = string
  default     = "product"
}

variable "services" {
  description = "Services deployed to ECS/EC2"
  type = map(object({
    image         = string
    cpu           = number
    memory        = number
    desired_count = number
    port          = number
  }))
  default = {
    api = {
      image         = "public.ecr.aws/docker/library/hello-world:latest"
      cpu           = 256
      memory        = 512
      desired_count = 2
      port          = 8000
    }
    worker = {
      image         = "public.ecr.aws/docker/library/busybox:latest"
      cpu           = 256
      memory        = 512
      desired_count = 1
      port          = 8081
    }
    web = {
      image         = "public.ecr.aws/nginx/nginx:latest"
      cpu           = 256
      memory        = 512
      desired_count = 2
      port          = 80
    }
  }
}
