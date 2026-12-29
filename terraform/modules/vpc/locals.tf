locals {
  common_tags = merge(
    {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "Terraform"
    },
    var.common_tags
  )

  nat_gateway_count = var.single_nat_gateway ? 1 : length(var.public_subnet_cidrs)
}
