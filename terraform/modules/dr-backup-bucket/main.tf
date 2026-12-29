resource "aws_s3_bucket" "velero" {
  #checkov:skip=CKV_AWS_18:Access logging adds S3 storage cost for Velero backup storage.
  #checkov:skip=CKV_AWS_144:This bucket is itself the cross-region DR backup destination in us-west-2.
  #checkov:skip=CKV_AWS_145:Uses KMS when kms_key_arn is provided, otherwise AES256 for DR cost control.
  #checkov:skip=CKV2_AWS_62:Event notifications are not required for Velero backup writes.
  bucket        = var.bucket_name
  force_destroy = var.force_destroy

  tags = merge(var.common_tags, {
    Name    = var.bucket_name
    Purpose = "velero-dr-backups"
  })
}

resource "aws_s3_bucket_versioning" "velero" {
  bucket = aws_s3_bucket.velero.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "velero" {
  bucket = aws_s3_bucket.velero.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = var.kms_key_arn != null ? "aws:kms" : "AES256"
      kms_master_key_id = var.kms_key_arn
    }
    bucket_key_enabled = var.kms_key_arn != null ? true : null
  }
}

resource "aws_s3_bucket_public_access_block" "velero" {
  bucket                  = aws_s3_bucket.velero.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "velero" {
  bucket = aws_s3_bucket.velero.id

  rule {
    id     = "velero-backup-retention"
    status = "Enabled"

    filter {}

    transition {
      days          = var.transition_standard_ia_days
      storage_class = "STANDARD_IA"
    }

    expiration {
      days = var.expiration_days
    }

    noncurrent_version_expiration {
      noncurrent_days = var.expiration_days
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}
