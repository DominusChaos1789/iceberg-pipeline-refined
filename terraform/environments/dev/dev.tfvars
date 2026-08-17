aws_region  = "us-east-1"
environment = "dev"

landing_bucket      = "augusta-nexa-dev-providers-landing"
landing_prefix_root = "external/datanexa/transacciones/empatia/transcripciones/"

refined_bucket = "augusta-nexa-dev-refined"
refined_prefix = "transacciones/transcripciones/empatia/"

glue_catalog_id    = "glue_catalog"
glue_database_name = "transacciones_transcripciones_empatia"
glue_table_name    = "transcripciones"

scripts_bucket = "augusta-nexa-dev-refined"
scripts_prefix = "scripts/glue_jobs/transcripciones_empatia/"

campaign_map = {
  BDO = {
    cliente_prefijo   = "BDO"
    operacion_prefijo = "SAC"
    caso_uso_id       = "bdo_sac_empatia_test_use_case"
  }
  # Onboard future campaigns by adding entries here -- no other change needed:
  # BDB = {
  #   cliente_prefijo   = "BDB"
  #   operacion_prefijo = "SAC"
  #   caso_uso_id       = "bdb_sac_empatia_use_case"
  # }
  # BPP = {
  #   cliente_prefijo   = "BPP"
  #   operacion_prefijo = "SAC"
  #   caso_uso_id       = "bpp_sac_empatia_use_case"
  # }
}

glue_worker_type         = "G.1X"
glue_number_of_workers   = 2
glue_max_concurrent_runs = 8

# Set to true only after confirming the landing bucket's S3 notification
# configuration isn't already managed elsewhere (see variables.tf).
enable_bucket_eventbridge_notifications = false
