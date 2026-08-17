# iceberg-pipeline-refined

Loads JSON transcription files (Genesys/Empatia conversations) from the
landing bucket into a consolidated **Iceberg** table in the refined bucket,
renaming fields to the target contract on the way in.

- **Source**: `s3://augusta-nexa-dev-providers-landing/external/datanexa/transacciones/empatia/transcripciones/<CAMPAIGN>/*.json`
- **Target (Iceberg table)**: `s3://augusta-nexa-dev-refined/transacciones/transcripciones/empatia/`
  Glue Catalog: `glue_catalog.transacciones_transcripciones_empatia.transcripciones`

`<CAMPAIGN>` is the folder right under `.../transcripciones/` (`BDO` today,
`BDB`/`BPP` later). The table is a **single** table for all campaigns,
partitioned by `cliente_prefijo` + day of `interaccion_fecha_inicio` — so
onboarding a new campaign is a config change (add one entry to
`campaign_map`), not new infrastructure.

## Architecture

```
S3 (landing bucket)                         S3 (refined bucket)
 external/datanexa/.../transcripciones/          transacciones/transcripciones/empatia/
   BDO/*.json  ─┐                                  (Iceberg table, partitioned by
   BDB/*.json  ─┼─ Object Created ──▶ EventBridge   cliente_prefijo, day(interaccion_fecha_inicio))
   BPP/*.json  ─┘                          │              ▲
                                            ▼              │
                                        Lambda        MERGE INTO ... ON interaccion_id
                                  (trigger_glue_job)        │
                                            │                │
                                            └──▶ AWS Glue job (Spark, Iceberg)
                                                 transform_transcripciones.py
```

1. A new JSON file lands under a campaign folder.
2. S3 emits an *Object Created* event to EventBridge; a rule filters on the
   shared `transcripciones/` prefix and invokes the Lambda.
3. The Lambda reads the campaign code from the object key (e.g. `BDO`),
   looks it up in `CAMPAIGN_MAP`, and starts the Glue job for **just that
   file**, passing `cliente_prefijo` / `operacion_prefijo` / `caso_uso_id`.
4. The Glue job renames fields, stamps the constants, and `MERGE INTO`s the
   row into the Iceberg table keyed on `interaccion_id` — so a retried or
   duplicated trigger event is a no-op, not a duplicate row.

## Field mapping

| Source (landing JSON) | Target (Iceberg column)     |
|------------------------|------------------------------|
| `client_dni_type`      | `consumidor_tipo_id`         |
| `client_dni`           | `consumidor_id`               |
| `client_name`          | `consumidor_nombre`           |
| `client_last_name`     | `consumidor_apellido`         |
| `person_type`          | `consumidor_tipo_persona`     |
| `genesys_cloud_id`     | `conversacion_id`             |
| `trace_id`             | `interaccion_id`              |
| `started_at`           | `interaccion_fecha_inicio` (timestamp) |
| `exported_at`          | `interaccion_fecha_fin` (timestamp)    |
| `turns`                | `interaccion_turnos`          |
| `interaction_result`   | `interaccion_resultado`       |
| `messages`              | `interaccion_contenido`       |
| `tenant_id`             | `tenant_id` (unchanged)       |
| *(constant, per campaign)* | `cliente_prefijo` (e.g. `BDO`) |
| *(constant, per campaign)* | `operacion_prefijo` (e.g. `SAC`) |
| *(constant, per campaign)* | `caso_uso_id` (e.g. `bdo_sac_empatia_test_use_case`) |
| *(added)*               | `fecha_carga` — ingestion timestamp |
| *(added)*               | `source_file` — full S3 URI of the source object |

Full DDL lives in [`scripts/glue/transform_transcripciones.py`](scripts/glue/transform_transcripciones.py).

## Repo layout

```
scripts/
  glue/transform_transcripciones.py   # PySpark ETL: rename, stamp, MERGE INTO Iceberg
  lambda/trigger_glue_job.py          # EventBridge -> derives campaign -> starts Glue job
terraform/
  main.tf, variables.tf, outputs.tf, providers.tf, versions.tf
  environments/dev/dev.tfvars
  modules/
    glue_catalog/     # Glue database (table is created by the Spark job)
    glue_job/         # IAM role, script upload, aws_glue_job
    lambda_trigger/   # IAM role, Lambda, EventBridge rule/target
```

## Deploy

```bash
cd terraform
terraform init
terraform plan  -var-file=environments/dev/dev.tfvars
terraform apply -var-file=environments/dev/dev.tfvars
```

Prerequisites / things to confirm before `apply`:

- The `landing_bucket` and `refined_bucket` already exist (this repo does not
  create them) and the AWS credentials in use can write IAM roles, Glue, and
  Lambda resources.
- **EventBridge notifications on the landing bucket**: `aws_s3_bucket_notification`
  is authoritative for a bucket's *entire* notification config. If the landing
  bucket already has notifications configured by another team/pipeline, setting
  `enable_bucket_eventbridge_notifications = true` here can silently remove
  them. Leave it `false` (default) and enable EventBridge on the bucket
  out-of-band if that's the case.

## Onboarding a new campaign (e.g. BDB, BPP)

No script or Terraform module change needed — just add an entry to
`campaign_map` in `terraform/environments/dev/dev.tfvars` (or the `var`) and
re-apply:

```hcl
campaign_map = {
  BDO = { cliente_prefijo = "BDO", operacion_prefijo = "SAC", caso_uso_id = "bdo_sac_empatia_test_use_case" }
  BDB = { cliente_prefijo = "BDB", operacion_prefijo = "SAC", caso_uso_id = "bdb_sac_empatia_use_case" }
}
```

Files landing under `.../transcripciones/BDB/*.json` will then be picked up
by the same Glue job/table automatically.

## Notes / tradeoffs

- **Per-file Glue runs**: the Lambda starts one job run per new object rather
  than batching, matching the "S3 event → Lambda → Glue" trigger design. Glue
  job startup is ~1 minute; `glue_max_concurrent_runs` (default 8) lets bursts
  of files process in parallel. If volume grows high enough that this becomes
  costly, switch the Lambda to batch keys (e.g. via an SQS buffer) or move to
  a scheduled trigger that processes the whole prefix in one run — the Spark
  script already supports reading a whole prefix (used for manual/on-demand
  runs today).
- **Idempotency**: `MERGE INTO ... ON interaccion_id` makes re-processing the
  same file (retries, re-drives) safe without relying on Glue job bookmarks.
