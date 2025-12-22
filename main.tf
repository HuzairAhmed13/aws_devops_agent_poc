provider "aws" {
  region = "us-east-1"
}

# 1. Resource Group (The Agent uses this to find your app)
resource "aws_resourcegroups_group" "finops_demo_app" {
  name = "FinOps-Demo-Application"
  resource_query {
    query = <<JSON
    {
      "ResourceTypeFilters": ["AWS::Lambda::Function"],
      "TagFilters": [{ "Key": "System", "Values": ["FinOpsDemo"] }]
    }
    JSON
  }
}

# 2. IAM Role for Lambda
resource "aws_iam_role" "lambda_role" {
  name = "devops_agent_demo_role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17", Statement = [{ Action = "sts:AssumeRole", Effect = "Allow", Principal = { Service = "lambda.amazonaws.com" } }]
  })
}
resource "aws_iam_role_policy_attachment" "lambda_basic" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# 3. The "Victim" Lambda
data "archive_file" "lambda_zip" {
  type        = "zip"
  output_path = "lambda_function.zip"
  source_file = "index.py" # Uses your local index.py
}

resource "aws_lambda_function" "demo_function" {
  function_name = "Invoice-Processor-Service"
  role          = aws_iam_role.lambda_role.arn
  handler       = "index.lambda_handler"
  runtime       = "python3.9"
  filename      = data.archive_file.lambda_zip.output_path
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256
  timeout       = 15
  tags = { System = "FinOpsDemo" }
}

# 4. The "FinOps" Alarm (Custom Metric)
resource "aws_cloudwatch_metric_alarm" "burn_rate_alarm" {
  alarm_name          = "Critical-Budget-Burn-Rate"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "1"
  metric_name         = "EstimatedHourlySpend"
  namespace           = "FinOps/BusinessMetrics"
  period              = "60"
  statistic           = "Maximum"
  threshold           = "50"
  alarm_description   = "URGENT: Service burn rate has exceeded $50/hr."
}

# 5. The "DevOps" Alarm (Standard Errors - Guarantees Auto-Trigger)
resource "aws_cloudwatch_metric_alarm" "error_alarm" {
  alarm_name          = "Invoice-Service-Errors"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = "1"
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = "60"
  statistic           = "Sum"
  threshold           = "1"
  dimensions = { FunctionName = aws_lambda_function.demo_function.function_name }
}