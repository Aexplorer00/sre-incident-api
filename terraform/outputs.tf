output "lambda_url" {
  description = "Live URL of the SRE Incident API"
  value       = aws_lambda_function_url.incident_api.function_url
}

output "github_actions_role_arn" {
  description = "ARN of the IAM Role GitHub Actions assumes via OIDC"
  value       = aws_iam_role.github_actions.arn
}

output "oidc_provider_arn" {
  description = "ARN of the GitHub OIDC Identity Provider in AWS"
  value       = aws_iam_openid_connect_provider.github.arn
}
