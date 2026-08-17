provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "iceberg-pipeline-refined"
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}
