output "dynamodb_table_name" {
  value = aws_dynamodb_table.volunteers.name
}

output "table_arn" {
  value = aws_dynamodb_table.volunteers.arn
}

output "gsi_name" {
  value = "ngo_id-index"
}
