aws_region   = "us-east-1"
project_name = "solidarytech"
environment  = "prod"

finops_tags = {
  project     = "SolidaryTech"
  environment = "Production"
  cost_center = "NGO-Core"
}

apps = {
  ngo-service = {
    database_name = "ngo_db"
  }
  donation-service = {
    database_name = "donation_db"
  }
  volunteer-service = {}
}

app_service_accounts = [
  "system:serviceaccount:solidarytech-donation:donation-service",
  "system:serviceaccount:solidarytech-volunteer:volunteer-service",
]

velero_backup_bucket_name = "solidarytech-velero-dr-backups"

vpc_cidr             = "10.42.0.0/16"
public_subnet_cidrs  = ["10.42.1.0/24", "10.42.2.0/24"]
private_subnet_cidrs = ["10.42.101.0/24", "10.42.102.0/24"]
single_nat_gateway   = false

db_username              = "solidarytech"
rds_instance_class       = "db.t4g.micro"
rds_allocated_storage_gb = 20
multi_az                 = false
dynamodb_table_name      = "SolidaryTechVolunteers"

eks_node_instance_types = ["t3.medium"]
eks_desired_nodes       = 3
eks_min_nodes           = 2
eks_max_nodes           = 5

monthly_budget_usd = 250
