variable "environment" {
  type = string
}

variable "landing_bucket" {
  type = string
}

variable "landing_prefix_root" {
  type = string
}

variable "refined_bucket" {
  type = string
}

variable "refined_prefix" {
  type = string
}

variable "scripts_bucket" {
  type = string
}

variable "scripts_prefix" {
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

variable "default_campaign" {
  type = object({
    cliente_prefijo   = string
    operacion_prefijo = string
    caso_uso_id       = string
  })
}

variable "glue_worker_type" {
  type = string
}

variable "number_of_workers" {
  type = number
}

variable "max_concurrent_runs" {
  type = number
}

variable "script_local_path" {
  type = string
}
