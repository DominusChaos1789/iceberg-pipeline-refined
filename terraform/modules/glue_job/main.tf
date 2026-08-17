resource "aws_s3_object" "script" {
  bucket = var.scripts_bucket
  key    = "${var.scripts_prefix}transform_transcripciones.py"
  source = var.script_local_path
  etag   = filemd5(var.script_local_path)
}

locals {
  warehouse_uri = "s3://${var.refined_bucket}/${var.refined_prefix}"

  iceberg_spark_confs = join(" ", [
    "--conf spark.sql.catalog.${var.glue_catalog_id}=org.apache.iceberg.spark.SparkCatalog",
    "--conf spark.sql.catalog.${var.glue_catalog_id}.warehouse=${local.warehouse_uri}",
    "--conf spark.sql.catalog.${var.glue_catalog_id}.catalog-impl=org.apache.iceberg.aws.glue.GlueCatalog",
    "--conf spark.sql.catalog.${var.glue_catalog_id}.io-impl=org.apache.iceberg.aws.s3.S3FileIO",
    "--conf spark.sql.extensions=org.apache.iceberg.spark.extensions.IcebergSparkSessionExtensions",
  ])
}

resource "aws_glue_job" "this" {
  name              = "transcripciones-empatia-${var.environment}"
  role_arn          = aws_iam_role.glue_job.arn
  glue_version      = "4.0"
  worker_type       = var.glue_worker_type
  number_of_workers = var.number_of_workers
  max_retries       = 1
  timeout           = 15

  execution_property {
    max_concurrent_runs = var.max_concurrent_runs
  }

  command {
    name            = "glueetl"
    script_location = "s3://${var.scripts_bucket}/${aws_s3_object.script.key}"
    python_version  = "3"
  }

  default_arguments = {
    "--job-language"                     = "python"
    "--datalake-formats"                 = "iceberg"
    "--enable-metrics"                   = "true"
    "--enable-continuous-cloudwatch-log" = "true"
    "--conf"                             = local.iceberg_spark_confs

    "--dst_catalog"  = var.glue_catalog_id
    "--dst_database" = var.glue_database_name
    "--dst_table"    = var.glue_table_name
    "--dst_location" = local.warehouse_uri

    # Defaults used for manual/on-demand runs; the EventBridge-triggered
    # Lambda always overrides src_bucket/src_key/campaign fields per file.
    "--src_bucket"        = var.landing_bucket
    "--src_key"           = "${var.landing_prefix_root}${var.default_campaign.cliente_prefijo}/"
    "--cliente_prefijo"   = var.default_campaign.cliente_prefijo
    "--operacion_prefijo" = var.default_campaign.operacion_prefijo
    "--caso_uso_id"       = var.default_campaign.caso_uso_id
  }
}
