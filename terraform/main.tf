locals {
  is_ecs = var.deployment_target == "ecs"
  is_ec2 = var.deployment_target == "ec2"

  common_tags = {
    Project              = var.project_name
    Environment          = var.environment
    Owner                = var.owner
    CostCenter           = var.cost_center
    BusinessUnit         = var.business_unit
    ManagedBy            = "terraform"
    FinOpsEnabled        = "true"
    FocusWorkloadName    = var.project_name
    FocusWorkloadEnv     = var.environment
    FocusCostCenter      = var.cost_center
    FocusApplication     = "runtime-services"
    FocusBillingCategory = "production"
  }
}

resource "aws_vpc" "main" {
  cidr_block           = "10.42.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = merge(local.common_tags, { Name = "${var.project_name}-vpc" })
}

resource "aws_subnet" "main" {
  count                   = 2
  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(aws_vpc.main.cidr_block, 4, count.index)
  map_public_ip_on_launch = true
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  tags = merge(local.common_tags, {
    Name = "${var.project_name}-subnet-${count.index + 1}"
  })
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags   = merge(local.common_tags, { Name = "${var.project_name}-igw" })
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  tags   = merge(local.common_tags, { Name = "${var.project_name}-public-rt" })
}

resource "aws_route" "default_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.main.id
}

resource "aws_route_table_association" "public" {
  count          = length(aws_subnet.main)
  subnet_id      = aws_subnet.main[count.index].id
  route_table_id = aws_route_table.public.id
}

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_security_group" "services" {
  name        = "${var.project_name}-services-sg"
  description = "Shared security group for example services"
  vpc_id      = aws_vpc.main.id
  tags        = merge(local.common_tags, { Name = "${var.project_name}-services-sg" })
}

resource "aws_vpc_security_group_egress_rule" "allow_all_outbound" {
  security_group_id = aws_security_group.services.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_vpc_security_group_ingress_rule" "allow_http" {
  security_group_id = aws_security_group.services.id
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "allow_api" {
  security_group_id = aws_security_group.services.id
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 8000
  to_port           = 8000
  ip_protocol       = "tcp"
}

resource "aws_cloudwatch_log_group" "service_logs" {
  name              = "/${var.project_name}/services"
  retention_in_days = 14
  tags              = merge(local.common_tags, { Name = "${var.project_name}-logs" })
}

# ECS path (enabled when deployment_target = "ecs")
resource "aws_ecs_cluster" "main" {
  count = local.is_ecs ? 1 : 0
  name  = "${var.project_name}-cluster"
  tags  = merge(local.common_tags, { Name = "${var.project_name}-cluster" })
}

resource "aws_iam_role" "ecs_task_execution" {
  count = local.is_ecs ? 1 : 0
  name  = "${var.project_name}-ecs-task-execution-role"
  tags  = local.common_tags

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "ecs-tasks.amazonaws.com"
      }
      Action = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ecs_task_execution_policy" {
  count      = local.is_ecs ? 1 : 0
  role       = aws_iam_role.ecs_task_execution[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_ecs_task_definition" "service" {
  for_each = local.is_ecs ? var.services : {}

  family                   = "${var.project_name}-${each.key}"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = tostring(each.value.cpu)
  memory                   = tostring(each.value.memory)
  execution_role_arn       = aws_iam_role.ecs_task_execution[0].arn
  tags                     = merge(local.common_tags, { Service = each.key })

  container_definitions = jsonencode([{
    name      = each.key
    image     = each.value.image
    essential = true
    portMappings = [{
      containerPort = each.value.port
      hostPort      = each.value.port
      protocol      = "tcp"
    }]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        "awslogs-group"         = aws_cloudwatch_log_group.service_logs.name
        "awslogs-region"        = var.aws_region
        "awslogs-stream-prefix" = each.key
      }
    }
  }])
}

resource "aws_ecs_service" "service" {
  for_each = local.is_ecs ? var.services : {}

  name            = "${var.project_name}-${each.key}"
  cluster         = aws_ecs_cluster.main[0].id
  task_definition = aws_ecs_task_definition.service[each.key].arn
  desired_count   = each.value.desired_count
  launch_type     = "FARGATE"
  tags            = merge(local.common_tags, { Service = each.key })

  network_configuration {
    subnets          = aws_subnet.main[*].id
    security_groups  = [aws_security_group.services.id]
    assign_public_ip = true
  }
}

# EC2 path (enabled when deployment_target = "ec2")
resource "aws_iam_role" "ec2_role" {
  count = local.is_ec2 ? 1 : 0
  name  = "${var.project_name}-ec2-role"
  tags  = local.common_tags

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
      Action = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ec2_ssm_core" {
  count      = local.is_ec2 ? 1 : 0
  role       = aws_iam_role.ec2_role[0].name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ec2_profile" {
  count = local.is_ec2 ? 1 : 0
  name  = "${var.project_name}-ec2-profile"
  role  = aws_iam_role.ec2_role[0].name
  tags  = local.common_tags
}

resource "aws_launch_template" "service" {
  for_each = local.is_ec2 ? var.services : {}

  name_prefix   = "${var.project_name}-${each.key}-lt-"
  image_id      = data.aws_ami.amazon_linux.id
  instance_type = "t3.small"

  iam_instance_profile {
    name = aws_iam_instance_profile.ec2_profile[0].name
  }

  vpc_security_group_ids = [aws_security_group.services.id]

  user_data = base64encode(templatefile("${path.module}/templates/ec2-user-data.sh.tftpl", {
    service_name = each.key
    image        = each.value.image
    service_port = each.value.port
  }))

  tag_specifications {
    resource_type = "instance"
    tags          = merge(local.common_tags, { Service = each.key })
  }

  tags = merge(local.common_tags, { Service = each.key })
}

resource "aws_autoscaling_group" "service" {
  for_each = local.is_ec2 ? var.services : {}

  name                = "${var.project_name}-${each.key}-asg"
  desired_capacity    = each.value.desired_count
  max_size            = max(each.value.desired_count + 2, 2)
  min_size            = 1
  vpc_zone_identifier = aws_subnet.main[*].id
  tags = [
    for key, value in merge(local.common_tags, { Service = each.key }) : {
      key                 = key
      value               = value
      propagate_at_launch = true
    }
  ]

  launch_template {
    id      = aws_launch_template.service[each.key].id
    version = "$Latest"
  }
}

data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}
