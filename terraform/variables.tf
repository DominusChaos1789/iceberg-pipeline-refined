variable "aws_region" {
  description = "AWS region to deploy into"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name (dev, qa, prod...)"
  type        = string
  default     = "dev"
}

# --- Landing (source) ---

variable "landing_bucket" {
  description = "S3 bucket holding the raw JSON transcriptions"
  type        = string
  default     = "augusta-nexa-dev-providers-landing"
}

variable "landing_prefix_root" {
  description = <<-EOT
    Common prefix under which every campaign folder (BDO, BDB, BPP...) lands.
    A new object's key must look like "<this prefix>/<CAMPAIGN>/<file>.json".
  EOT
  type        = string
  default     = "external/datanexa/transacciones/empatia/transcripciones/"
}

# --- Refined (target Iceberg table) ---

variable "refined_bucket" {
  description = "S3 bucket backing the refined Iceberg table"
  type        = string
  default     = "augusta-nexa-dev-refined"
}

variable "refined_prefix" {
  description = "Prefix (table location) shared by all campaigns in the consolidated table"
  type        = string
  default     = "transacciones/transcripciones/empatia/"
}

variable "glue_catalog_id" {
  description = "Spark/Glue catalog name used in SQL identifiers (glue_catalog.<db>.<table>)"
  type        = string
  default     = "glue_catalog"
}

variable "glue_database_name" {
  description = "Glue Data Catalog database for the consolidated Iceberg table"
  type        = string
  default     = "transacciones_transcripciones_empatia"
}

variable "glue_table_name" {
  description = "Iceberg table name, shared across campaigns (partitioned by cliente_prefijo)"
  type        = string
  default     = "transcripciones"
}

# --- Scripts artifact storage ---

variable "scripts_bucket" {
  description = "S3 bucket where the Glue job script is uploaded (defaults to the refined bucket)"
  type        = string
  default     = "augusta-nexa-dev-refined"
}

variable "scripts_prefix" {
  description = "Prefix under scripts_bucket for Glue job artifacts"
  type        = string
  default     = "scripts/glue_jobs/transcripciones_empatia/"
}

# --- Campaign map (extend this to onboard BDB, BPP, etc. -- no code change needed) ---

variable "campaign_map" {
  description = "Maps the campaign folder name (as it appears in the S3 key) to the constant fields stamped on each row"
  type = map(object({
    cliente_prefijo   = string
    operacion_prefijo = string
    caso_uso_id       = string
  }))
  default = {
    BDO = {
      cliente_prefijo   = "BDO"
      operacion_prefijo = "SAC"
      caso_uso_id       = "bdo_sac_empatia_test_use_case"
    }
  }
}

# --- Glue job sizing ---

variable "glue_worker_type" {
  type    = string
  default = "G.1X"
}

variable "glue_number_of_workers" {
  type    = number
  default = 2
}

variable "glue_max_concurrent_runs" {
  description = "How many files can be processed by concurrent Glue job runs at once"
  type        = number
  default     = 8
}

# --- Lambda trigger ---

variable "enable_bucket_eventbridge_notifications" {
  description = <<-EOT
    Whether Terraform should turn on EventBridge notifications for landing_bucket.
    This call is AUTHORITATIVE for the bucket's whole notification configuration --
    if the landing bucket already has S3 notifications managed elsewhere (other
    teams/pipelines), enabling this here can clobber them. Leave false and enable
    EventBridge on the bucket out-of-band if that's the case.
  EOT
  type        = bool
  default     = false
}
