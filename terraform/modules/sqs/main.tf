resource "aws_sqs_queue" "donations_dlq" {
  name                      = "${var.project_name}-${var.environment}-donations-dlq"
  message_retention_seconds = 1209600
  kms_master_key_id         = var.kms_key_arn

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-${var.environment}-donations-dlq"
  })
}

resource "aws_sqs_queue" "donations" {
  name              = "${var.project_name}-${var.environment}-donations"
  kms_master_key_id = var.kms_key_arn

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.donations_dlq.arn
    maxReceiveCount     = var.max_receive_count
  })

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-${var.environment}-donations"
  })
}
