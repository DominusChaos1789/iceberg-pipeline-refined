# The Iceberg TABLE itself is created idempotently by the Glue Spark job
# (CREATE TABLE IF NOT EXISTS ... USING iceberg) so its schema has a single
# source of truth in scripts/glue/transform_transcripciones.py instead of
# drifting between Terraform and the ETL code. Terraform only owns the
# Glue database (namespace) that the table lives in.

resource "aws_glue_catalog_database" "this" {
  name        = var.glue_database_name
  description = "Refined Iceberg tables for transacciones/transcripciones/empatia (BDO, BDB, BPP, ...)"
}
