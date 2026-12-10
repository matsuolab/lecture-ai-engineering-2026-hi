output "aws_account_id" {
  description = "डिप्लॉयमेंट का AWS खाता ID (शेयर करते समय ज़रूरत हो तो छिपाएँ)"
  value       = data.aws_caller_identity.current.account_id
}

output "aws_region" {
  description = "डिप्लॉयमेंट का रीजन"
  value       = data.aws_region.current.region
}

output "cloudfront_url" {
  description = "ऐप का पब्लिक URL (CloudFront)"
  value       = "https://${aws_cloudfront_distribution.website.domain_name}"
}

output "api_gateway_url" {
  description = "API Gateway स्टेज URL"
  value       = "${aws_api_gateway_stage.prod.invoke_url}/"
}

output "chat_api_endpoint" {
  description = "फ़्रंटएंड में इस्तेमाल होने वाला चैट API URL"
  value       = local.chat_api_endpoint
}

output "model_id" {
  description = "Lambda जिस Bedrock मॉडल को कॉल करती है उसका ID"
  value       = var.model_id
}

output "chat_lambda_function_name" {
  description = "लॉग और टेस्ट के लिए चैट Lambda फ़ंक्शन का नाम"
  value       = aws_lambda_function.chat.function_name
}

output "user_pool_id" {
  description = "Cognito यूज़र पूल ID"
  value       = aws_cognito_user_pool.chatbot.id
}

output "user_pool_client_id" {
  description = "Cognito यूज़र पूल क्लाइंट ID"
  value       = aws_cognito_user_pool_client.chatbot.id
}

output "website_bucket_name" {
  description = "फ़्रंटएंड फ़ाइलों के लिए S3 बकेट का नाम"
  value       = aws_s3_bucket.website.bucket
}

output "cloudfront_distribution_id" {
  description = "कैश इनवैलिडेशन व अन्य कामों के लिए CloudFront डिस्ट्रिब्यूशन ID"
  value       = aws_cloudfront_distribution.website.id
}
