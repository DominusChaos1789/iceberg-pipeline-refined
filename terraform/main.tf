module "glue_catalog" {
  source = "./modules/glue_catalog"

  glue_database_name = var.glue_database_name
}

module "glue_job" {
  source = "./modules/glue_job"

  environment         = var.environment
  landing_bucket      = var.landing_bucket
  landing_prefix_root = var.landing_prefix_root
  refined_bucket      = var.refined_bucket
  refined_prefix      = var.refined_prefix
  scripts_bucket      = var.scripts_bucket
  scripts_prefix      = var.scripts_prefix
  glue_catalog_id     = var.glue_catalog_id
  glue_database_name  = module.glue_catalog.database_name
  glue_table_name     = var.glue_table_name
  default_campaign    = var.campaign_map["BDO"]
  glue_worker_type    = var.glue_worker_type
  number_of_workers   = var.glue_number_of_workers
  max_concurrent_runs = var.glue_max_concurrent_runs
  script_local_path   = "${path.module}/../scripts/glue/transform_transcripciones.py"
}

module "lambda_trigger" {
  source = "./modules/lambda_trigger"

  environment                             = var.environment
  landing_bucket                          = var.landing_bucket
  landing_prefix_root                     = var.landing_prefix_root
  glue_job_name                           = module.glue_job.job_name
  glue_job_arn                            = module.glue_job.job_arn
  glue_catalog_id                         = var.glue_catalog_id
  glue_database_name                      = module.glue_catalog.database_name
  glue_table_name                         = var.glue_table_name
  refined_table_location                  = "s3://${var.refined_bucket}/${var.refined_prefix}"
  campaign_map                            = var.campaign_map
  enable_bucket_eventbridge_notifications = var.enable_bucket_eventbridge_notifications
  lambda_local_path                       = "${path.module}/../scripts/lambda/trigger_glue_job.py"
}
