variable "environment" {
  type = string
}

variable "landing_bucket" {
  type = string
}

variable "landing_prefix_root" {
  type = string
}

variable "glue_job_name" {
  type = string
}

variable "glue_job_arn" {
  type = string
}

variable "glue_catalog_id" {
  type = string
}

variable "glue_database_name" {
  type = string
}

variable "glue_table_name" {
  type = string
}

variable "refined_table_location" {
  type = string
}

variable "campaign_map" {
  type = map(object({
    cliente_prefijo   = string
    operacion_prefijo = string
    caso_uso_id       = string
  }))
}

variable "enable_bucket_eventbridge_notifications" {
  type = bool
}

variable "lambda_local_path" {
  type = string
}
