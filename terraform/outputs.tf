output "deployment_target" {
  description = "Selected deployment target"
  value       = var.deployment_target
}

output "vpc_id" {
  description = "VPC ID used by ECS or EC2 path"
  value       = aws_vpc.main.id
}

output "ecs_cluster_name" {
  description = "ECS cluster name when deployment_target=ecs"
  value       = local.is_ecs ? aws_ecs_cluster.main[0].name : null
}

output "ecs_services" {
  description = "ECS service names when deployment_target=ecs"
  value       = local.is_ecs ? [for s in aws_ecs_service.service : s.name] : []
}

output "ec2_autoscaling_groups" {
  description = "ASG names when deployment_target=ec2"
  value       = local.is_ec2 ? [for g in aws_autoscaling_group.service : g.name] : []
}
