"""
Lambda trigger: new object under
  external/datanexa/transacciones/empatia/transcripciones/<CAMPAIGN>/...
in the landing bucket -> starts the Glue job that upserts it into the
shared Iceberg table, passing the right cliente_prefijo/operacion_prefijo/
caso_uso_id for that campaign.

Fires from an EventBridge rule on S3 "Object Created" events (see
terraform/modules/lambda_trigger). Adding a new campaign (e.g. BDB, BPP)
requires only adding an entry to the CAMPAIGN_MAP env var -- no code change.
"""
import json
import logging
import os

import boto3

logger = logging.getLogger()
logger.setLevel(logging.INFO)

glue = boto3.client("glue")

GLUE_JOB_NAME = os.environ["GLUE_JOB_NAME"]
LANDING_PREFIX_ROOT = os.environ["LANDING_PREFIX_ROOT"].rstrip("/") + "/"
DST_CATALOG = os.environ["DST_CATALOG"]
DST_DATABASE = os.environ["DST_DATABASE"]
DST_TABLE = os.environ["DST_TABLE"]
DST_LOCATION = os.environ["DST_LOCATION"]
CAMPAIGN_MAP = json.loads(os.environ["CAMPAIGN_MAP"])


def _extract_campaign_code(key: str) -> str | None:
    if not key.startswith(LANDING_PREFIX_ROOT):
        return None
    remainder = key[len(LANDING_PREFIX_ROOT):]
    if "/" not in remainder:
        return None
    return remainder.split("/", 1)[0].upper()


def handler(event, context):
    logger.info("Received event: %s", json.dumps(event))

    detail = event.get("detail", {})
    bucket = detail.get("bucket", {}).get("name")
    key = detail.get("object", {}).get("key")

    if not bucket or not key:
        logger.warning("Event missing bucket/key, skipping: %s", event)
        return {"skipped": True, "reason": "missing_bucket_or_key"}

    if not key.lower().endswith(".json"):
        logger.info("Ignoring non-JSON object: %s", key)
        return {"skipped": True, "reason": "not_json"}

    campaign_code = _extract_campaign_code(key)
    campaign_cfg = CAMPAIGN_MAP.get(campaign_code) if campaign_code else None

    if not campaign_cfg:
        logger.warning(
            "Object %s does not match a known campaign (got %s), skipping",
            key,
            campaign_code,
        )
        return {"skipped": True, "reason": "unknown_campaign", "campaign_code": campaign_code}

    job_args = {
        "--src_bucket": bucket,
        "--src_key": key,
        "--dst_catalog": DST_CATALOG,
        "--dst_database": DST_DATABASE,
        "--dst_table": DST_TABLE,
        "--dst_location": DST_LOCATION,
        "--cliente_prefijo": campaign_cfg["cliente_prefijo"],
        "--operacion_prefijo": campaign_cfg["operacion_prefijo"],
        "--caso_uso_id": campaign_cfg["caso_uso_id"],
    }

    response = glue.start_job_run(JobName=GLUE_JOB_NAME, Arguments=job_args)
    logger.info(
        "Started Glue job run %s for s3://%s/%s (campaign=%s)",
        response["JobRunId"],
        bucket,
        key,
        campaign_code,
    )

    return {"skipped": False, "job_run_id": response["JobRunId"], "campaign_code": campaign_code}
