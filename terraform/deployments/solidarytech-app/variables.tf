variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "environment" {
  type = string
}

variable "project_name" {
  type    = string
  default = "solidarytech"
}

variable "cluster_name" {
  type = string
}

variable "repo_url" {
  type    = string
  default = "https://github.com/jobucaldas/hackathon-DCLT.git"
}

variable "target_revision" {
  type    = string
  default = "t5"
}

variable "finops_tags" {
  description = "Mandatory FinOps cost-allocation tags applied via AWS provider default_tags."
  type = object({
    project     = string
    environment = string
    cost_center = string
  })
  default = {
    project     = "SolidaryTech"
    environment = "Production"
    cost_center = "NGO-Core"
  }

  validation {
    condition = (
      length(trimspace(var.finops_tags.project)) > 0 &&
      length(trimspace(var.finops_tags.environment)) > 0 &&
      length(trimspace(var.finops_tags.cost_center)) > 0
    )
    error_message = "finops_tags.project, finops_tags.environment, and finops_tags.cost_center must be non-empty strings."
  }
}
