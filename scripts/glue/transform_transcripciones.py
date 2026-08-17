"""
AWS Glue Spark job: empatia/transcripciones -> Iceberg (refined)

Reads a single JSON transcription file dropped in
  s3://<landing_bucket>/external/datanexa/transacciones/empatia/transcripciones/<CAMPAIGN>/...
renames fields to the target contract, stamps campaign/use-case metadata,
and upserts the row into the shared Iceberg table so BDO, BDB, BPP, etc.
all land in one table partitioned by cliente_prefijo.

The job is intentionally generic: which campaign a file belongs to is passed
in as job arguments by the triggering Lambda (see scripts/lambda/trigger_glue_job.py),
so no code change or redeploy is needed to onboard a new campaign.
"""
import sys

from awsglue.context import GlueContext
from awsglue.job import Job
from awsglue.utils import getResolvedOptions
from pyspark.context import SparkContext
from pyspark.sql import functions as F
from pyspark.sql.types import (
    ArrayType,
    IntegerType,
    StringType,
    StructField,
    StructType,
)

REQUIRED_ARGS = [
    "JOB_NAME",
    "src_bucket",
    "src_key",
    "dst_catalog",
    "dst_database",
    "dst_table",
    "dst_location",
    "cliente_prefijo",
    "operacion_prefijo",
    "caso_uso_id",
]

INPUT_SCHEMA = StructType(
    [
        StructField("tenant_id", StringType(), True),
        StructField("client_dni", StringType(), True),
        StructField("client_dni_type", StringType(), True),
        StructField("genesys_cloud_id", StringType(), True),
        StructField("trace_id", StringType(), True),
        StructField("interaction_result", StringType(), True),
        StructField("started_at", StringType(), True),
        StructField("exported_at", StringType(), True),
        StructField("turns", IntegerType(), True),
        StructField(
            "messages",
            ArrayType(
                StructType(
                    [
                        StructField("role", StringType(), True),
                        StructField("content", StringType(), True),
                    ]
                )
            ),
            True,
        ),
        StructField("person_type", StringType(), True),
        StructField("client_name", StringType(), True),
        StructField("client_last_name", StringType(), True),
    ]
)

TIMESTAMP_FORMAT = "yyyy-MM-dd'T'HH:mm:ssXXX"


def build_table_ddl(full_table_name: str, location: str) -> str:
    return f"""
    CREATE TABLE IF NOT EXISTS {full_table_name} (
        tenant_id                  string,
        consumidor_tipo_id         string,
        consumidor_id              string,
        consumidor_nombre          string,
        consumidor_apellido        string,
        consumidor_tipo_persona    string,
        conversacion_id            string,
        interaccion_id             string,
        interaccion_fecha_inicio   timestamp,
        interaccion_fecha_fin      timestamp,
        interaccion_turnos         int,
        interaccion_resultado      string,
        interaccion_contenido      array<struct<role: string, content: string>>,
        cliente_prefijo            string,
        operacion_prefijo          string,
        caso_uso_id                string,
        fecha_carga                timestamp,
        source_file                string
    )
    USING iceberg
    PARTITIONED BY (cliente_prefijo, days(interaccion_fecha_inicio))
    LOCATION '{location}'
    TBLPROPERTIES (
        'format-version' = '2',
        'write.target-file-size-bytes' = '134217728'
    )
    """


def main():
    args = getResolvedOptions(sys.argv, REQUIRED_ARGS)

    sc = SparkContext()
    glue_context = GlueContext(sc)
    spark = glue_context.spark_session
    job = Job(glue_context)
    job.init(args["JOB_NAME"], args)

    src_uri = f"s3://{args['src_bucket']}/{args['src_key']}"
    full_table_name = f"{args['dst_catalog']}.{args['dst_database']}.{args['dst_table']}"

    spark.sql(f"CREATE DATABASE IF NOT EXISTS {args['dst_catalog']}.{args['dst_database']}")
    spark.sql(build_table_ddl(full_table_name, args["dst_location"]))

    raw_df = (
        spark.read.option("multiLine", "true")
        .schema(INPUT_SCHEMA)
        .json(src_uri)
    )

    transformed_df = raw_df.select(
        F.col("tenant_id"),
        F.col("client_dni_type").alias("consumidor_tipo_id"),
        F.col("client_dni").alias("consumidor_id"),
        F.col("client_name").alias("consumidor_nombre"),
        F.col("client_last_name").alias("consumidor_apellido"),
        F.col("person_type").alias("consumidor_tipo_persona"),
        F.col("genesys_cloud_id").alias("conversacion_id"),
        F.col("trace_id").alias("interaccion_id"),
        F.to_timestamp(F.col("started_at"), TIMESTAMP_FORMAT).alias("interaccion_fecha_inicio"),
        F.to_timestamp(F.col("exported_at"), TIMESTAMP_FORMAT).alias("interaccion_fecha_fin"),
        F.col("turns").alias("interaccion_turnos"),
        F.col("interaction_result").alias("interaccion_resultado"),
        F.col("messages").alias("interaccion_contenido"),
        F.lit(args["cliente_prefijo"]).alias("cliente_prefijo"),
        F.lit(args["operacion_prefijo"]).alias("operacion_prefijo"),
        F.lit(args["caso_uso_id"]).alias("caso_uso_id"),
        F.current_timestamp().alias("fecha_carga"),
        F.lit(src_uri).alias("source_file"),
    ).filter(F.col("interaccion_id").isNotNull())

    transformed_df.createOrReplaceTempView("source_batch")

    spark.sql(
        f"""
        MERGE INTO {full_table_name} t
        USING source_batch s
        ON t.interaccion_id = s.interaccion_id
        WHEN MATCHED THEN UPDATE SET *
        WHEN NOT MATCHED THEN INSERT *
        """
    )

    job.commit()


if __name__ == "__main__":
    main()
