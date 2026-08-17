data "archive_file" "lambda" {
  type        = "zip"
  source_file = var.lambda_local_path
  output_path = "${path.module}/build/trigger_glue_job.zip"
}

resource "aws_lambda_function" "this" {
  function_name    = "trigger-transcripciones-glue-${var.environment}"
  role             = aws_iam_role.lambda.arn
  handler          = "trigger_glue_job.handler"
  runtime          = "python3.12"
  timeout          = 30
  filename         = data.archive_file.lambda.output_path
  source_code_hash = data.archive_file.lambda.output_base64sha256

  environment {
    variables = {
      GLUE_JOB_NAME       = var.glue_job_name
      LANDING_PREFIX_ROOT = var.landing_prefix_root
      DST_CATALOG         = var.glue_catalog_id
      DST_DATABASE        = var.glue_database_name
      DST_TABLE           = var.glue_table_name
      DST_LOCATION        = var.refined_table_location
      CAMPAIGN_MAP        = jsonencode(var.campaign_map)
    }
  }
}

# --- S3 (via EventBridge) -> Lambda ---
# The landing bucket must have EventBridge notifications enabled (either by
# this module, if enable_bucket_eventbridge_notifications = true, or already
# enabled out-of-band -- see the warning on that variable).

resource "aws_s3_bucket_notification" "eventbridge" {
  count       = var.enable_bucket_eventbridge_notifications ? 1 : 0
  bucket      = var.landing_bucket
  eventbridge = true
}

resource "aws_cloudwatch_event_rule" "new_transcripcion" {
  name        = "new-transcripcion-empatia-${var.environment}"
  description = "New JSON transcription object under ${var.landing_prefix_root} in ${var.landing_bucket}"

  event_pattern = jsonencode({
    source      = ["aws.s3"]
    detail-type = ["Object Created"]
    detail = {
      bucket = {
        name = [var.landing_bucket]
      }
      object = {
        key = [{
          prefix = var.landing_prefix_root
        }]
      }
    }
  })
}

resource "aws_cloudwatch_event_target" "lambda" {
  rule = aws_cloudwatch_event_rule.new_transcripcion.name
  arn  = aws_lambda_function.this.arn
}

resource "aws_lambda_permission" "allow_eventbridge" {
  statement_id  = "AllowEventBridgeInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.this.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.new_transcripcion.arn
}
