data "aws_iam_policy_document" "glue_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["glue.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "glue_job" {
  name               = "glue-transcripciones-empatia-${var.environment}"
  assume_role_policy = data.aws_iam_policy_document.glue_trust.json
}

# Baseline CloudWatch Logs / temp bucket permissions Glue jobs need.
resource "aws_iam_role_policy_attachment" "glue_service_role" {
  role       = aws_iam_role.glue_job.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSGlueServiceRole"
}

data "aws_iam_policy_document" "glue_job_policy" {
  statement {
    sid = "ReadLandingObjects"
    actions = [
      "s3:GetObject",
    ]
    resources = [
      "arn:aws:s3:::${var.landing_bucket}/${var.landing_prefix_root}*",
    ]
  }

  statement {
    sid = "ListLandingBucket"
    actions = [
      "s3:ListBucket",
    ]
    resources = ["arn:aws:s3:::${var.landing_bucket}"]
    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["${var.landing_prefix_root}*"]
    }
  }

  statement {
    sid = "ReadWriteRefinedTable"
    actions = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject",
    ]
    resources = [
      "arn:aws:s3:::${var.refined_bucket}/${var.refined_prefix}*",
      "arn:aws:s3:::${var.scripts_bucket}/${var.scripts_prefix}*",
    ]
  }

  statement {
    sid = "ListRefinedBucket"
    actions = [
      "s3:ListBucket",
    ]
    resources = ["arn:aws:s3:::${var.refined_bucket}"]
    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["${var.refined_prefix}*"]
    }
  }

  statement {
    sid = "GlueCatalogAccess"
    actions = [
      "glue:GetDatabase",
      "glue:CreateDatabase",
      "glue:GetTable",
      "glue:GetTables",
      "glue:CreateTable",
      "glue:UpdateTable",
      "glue:GetTableVersion",
      "glue:GetTableVersions",
      "glue:GetPartition",
      "glue:GetPartitions",
      "glue:CreatePartition",
      "glue:BatchCreatePartition",
      "glue:UpdatePartition",
    ]
    resources = [
      "arn:aws:glue:*:*:catalog",
      "arn:aws:glue:*:*:database/${var.glue_database_name}",
      "arn:aws:glue:*:*:table/${var.glue_database_name}/${var.glue_table_name}",
    ]
  }
}

resource "aws_iam_role_policy" "glue_job" {
  name   = "glue-transcripciones-empatia-${var.environment}"
  role   = aws_iam_role.glue_job.id
  policy = data.aws_iam_policy_document.glue_job_policy.json
}
