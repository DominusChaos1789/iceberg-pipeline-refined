output "glue_database_name" {
  value = module.glue_catalog.database_name
}

output "glue_table_full_name" {
  value = "${var.glue_catalog_id}.${module.glue_catalog.database_name}.${var.glue_table_name}"
}

output "glue_table_location" {
  value = "s3://${var.refined_bucket}/${var.refined_prefix}"
}

output "glue_job_name" {
  value = module.glue_job.job_name
}

output "lambda_function_name" {
  value = module.lambda_trigger.function_name
}

output "eventbridge_rule_name" {
  value = module.lambda_trigger.rule_name
}
