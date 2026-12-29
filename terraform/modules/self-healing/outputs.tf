output "lambda_function_name" {
  value = aws_lambda_function.restart.function_name
}

output "lambda_function_arn" {
  value = aws_lambda_function.restart.arn
}

output "lambda_function_url" {
  value = aws_lambda_function_url.restart.function_url
}

output "webhook_secret_name" {
  value = aws_secretsmanager_secret.webhook.name
}
