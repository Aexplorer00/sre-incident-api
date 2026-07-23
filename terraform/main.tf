terraform {
  required_version = ">= 1.5"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Remote state in S3 (create this bucket manually once before running)
  backend "s3" {
    bucket         = "YOUR-TERRAFORM-STATE-BUCKET"   # ← Replace after lunch
    key            = "sre-incident-api/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "terraform-state-lock"
    encrypt        = true
  }
}

provider "aws" {
  region = var.aws_region
}

locals {
  app_name = "${var.project_name}-${var.environment}"
  common_tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "Terraform"
    DeployedBy  = "GitHub-Actions-OIDC"
  }
}

# ─────────────────────────────────────────────────────────────────
# OIDC Identity Provider for GitHub Actions
# This is the BRIDGE between GitHub and AWS IAM
# ─────────────────────────────────────────────────────────────────
resource "aws_iam_openid_connect_provider" "github" {
  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]

  # GitHub's OIDC thumbprint (stable, rarely changes)
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1"]
}

# ─────────────────────────────────────────────────────────────────
# IAM Role — Assumed by GitHub Actions via OIDC (NO static keys!)
# ─────────────────────────────────────────────────────────────────
resource "aws_iam_role" "github_actions" {
  name = "${local.app_name}-github-actions-role"
  tags = local.common_tags

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = aws_iam_openid_connect_provider.github.arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
        }
        StringLike = {
          # CRITICAL: Only allow YOUR GitHub repo — not any other repo!
          "token.actions.githubusercontent.com:sub" = "repo:${var.github_repo}:*"
        }
      }
    }]
  })
}

# What can GitHub Actions DO after assuming this role?
resource "aws_iam_role_policy" "github_actions_permissions" {
  name = "deploy-permissions"
  role = aws_iam_role.github_actions.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "lambda:*",
          "iam:PassRole",
          "iam:GetRole",
          "iam:CreateRole",
          "iam:AttachRolePolicy",
          "s3:GetObject", "s3:PutObject", "s3:ListBucket",
          "dynamodb:GetItem", "dynamodb:PutItem", "dynamodb:DeleteItem"
        ]
        Resource = "*"
      }
    ]
  })
}

# ─────────────────────────────────────────────────────────────────
# Lambda Execution Role (separate from GitHub Actions role)
# ─────────────────────────────────────────────────────────────────
resource "aws_iam_role" "lambda_exec" {
  name = "${local.app_name}-lambda-exec-role"
  tags = local.common_tags

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "lambda_logs" {
  role       = aws_iam_role.lambda_exec.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# ─────────────────────────────────────────────────────────────────
# Lambda Function
# ─────────────────────────────────────────────────────────────────
data "archive_file" "lambda_zip" {
  type        = "zip"
  source_dir  = "${path.module}/../app"
  output_path = "${path.module}/lambda_package.zip"
}

resource "aws_lambda_function" "incident_api" {
  function_name    = local.app_name
  filename         = data.archive_file.lambda_zip.output_path
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256
  role             = aws_iam_role.lambda_exec.arn
  handler          = "main.handler"       # mangum wraps FastAPI for Lambda
  runtime          = "python3.11"
  timeout          = 30
  memory_size      = 256
  tags             = local.common_tags
}

resource "aws_lambda_function_url" "incident_api" {
  function_name      = aws_lambda_function.incident_api.function_name
  authorization_type = "NONE"
}
