# ==========================
# DATASOURCES - Account ID
# ==========================


data "aws_caller_identity" "current" {}

data "aws_iam_policy_document" "kms_policy" {

  # 1. Break-glass (do NOT remove unless you replace it)
  statement {
    sid    = "EnableRootAccess"
    effect = "Allow"

    principals {
      type        = "AWS"
      identifiers = [
        "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
      ]
    }

    actions   = ["kms:*"]
    resources = ["*"]
  }

  # 2. Workload role ONLY (your EC2 role)
  statement {
    sid    = "AllowWorkloadUseOfKey"
    effect = "Allow"

    principals {
      type        = "AWS"
      identifiers = [
        aws_iam_role.novapay_workload_s3_role.arn
      ]
    }

    actions = [
      "kms:GenerateDataKey",
      "kms:Decrypt"
    ]

    resources = ["*"]

    # Scoped to S3 usage only
    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = [
        "s3.${var.region}.amazonaws.com"
      ]
    }

    #  Scoped to  bucket only
    condition {
      test     = "StringLike"
      variable = "kms:EncryptionContext:aws:s3:arn"
      values   = [
        "${aws_s3_bucket.novapay_s3.arn}/*"
      ]
    }
  }
}
