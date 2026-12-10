# ------------------------------------------------------------
# API का एंट्री पॉइंट: Amazon API Gateway (REST API) और Cognito ऑथेंटिकेशन
#   POST /chat → Lambda (Cognito टोकन ज़रूरी)
#   OPTIONS → CORS प्रीफ़्लाइट रिस्पॉन्स (बिना ऑथेंटिकेशन)
# ------------------------------------------------------------
locals {
  cors_allow_headers = "Content-Type,X-Amz-Date,Authorization,X-Api-Key,X-Amz-Security-Token"
  cors_allow_methods = "OPTIONS,GET,PUT,POST,DELETE,PATCH,HEAD"

  # config.js से फ़्रंटएंड को दिया गया चैट API URL
  chat_api_endpoint = "${aws_api_gateway_stage.prod.invoke_url}/${aws_api_gateway_resource.chat.path_part}"
}

resource "aws_api_gateway_rest_api" "chatbot" {
  name        = "${var.project_name}-api"
  description = "API for Bedrock Converse chatbot"
}

resource "aws_api_gateway_resource" "chat" {
  rest_api_id = aws_api_gateway_rest_api.chatbot.id
  parent_id   = aws_api_gateway_rest_api.chatbot.root_resource_id
  path_part   = "chat"
}

# Authorization हेडर में Cognito यूज़र पूल के टोकन की जाँच करें।
resource "aws_api_gateway_authorizer" "cognito" {
  name            = "${var.project_name}-cognito-authorizer"
  rest_api_id     = aws_api_gateway_rest_api.chatbot.id
  type            = "COGNITO_USER_POOLS"
  provider_arns   = [aws_cognito_user_pool.chatbot.arn]
  identity_source = "method.request.header.Authorization"
}

# ---------- POST /chat → Lambda ----------
resource "aws_api_gateway_method" "chat_post" {
  rest_api_id   = aws_api_gateway_rest_api.chatbot.id
  resource_id   = aws_api_gateway_resource.chat.id
  http_method   = "POST"
  authorization = "COGNITO_USER_POOLS"
  authorizer_id = aws_api_gateway_authorizer.cognito.id
}

resource "aws_api_gateway_integration" "chat_post" {
  rest_api_id             = aws_api_gateway_rest_api.chatbot.id
  resource_id             = aws_api_gateway_resource.chat.id
  http_method             = aws_api_gateway_method.chat_post.http_method
  type                    = "AWS_PROXY" # अनुरोध सीधे Lambda को भेजें।
  integration_http_method = "POST"
  uri                     = aws_lambda_function.chat.invoke_arn
}

# API Gateway को Lambda कॉल करने की अनुमति दें।
resource "aws_lambda_permission" "api_gateway" {
  statement_id  = "AllowAPIGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.chat.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.chatbot.execution_arn}/*/POST/chat"
}

# ---------- OPTIONS (CORS प्रीफ़्लाइट) ----------
locals {
  cors_resources = {
    root = aws_api_gateway_rest_api.chatbot.root_resource_id
    chat = aws_api_gateway_resource.chat.id
  }
}

resource "aws_api_gateway_method" "options" {
  for_each = local.cors_resources

  rest_api_id   = aws_api_gateway_rest_api.chatbot.id
  resource_id   = each.value
  http_method   = "OPTIONS"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "options" {
  for_each = local.cors_resources

  rest_api_id = aws_api_gateway_rest_api.chatbot.id
  resource_id = each.value
  http_method = aws_api_gateway_method.options[each.key].http_method
  type        = "MOCK"

  request_templates = {
    "application/json" = "{ statusCode: 200 }"
  }
}

resource "aws_api_gateway_method_response" "options" {
  for_each = local.cors_resources

  rest_api_id = aws_api_gateway_rest_api.chatbot.id
  resource_id = each.value
  http_method = aws_api_gateway_method.options[each.key].http_method
  status_code = "204"

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers"     = true
    "method.response.header.Access-Control-Allow-Origin"      = true
    "method.response.header.Access-Control-Allow-Methods"     = true
    "method.response.header.Access-Control-Allow-Credentials" = true
  }
}

resource "aws_api_gateway_integration_response" "options" {
  for_each = local.cors_resources

  rest_api_id = aws_api_gateway_rest_api.chatbot.id
  resource_id = each.value
  http_method = aws_api_gateway_method.options[each.key].http_method
  status_code = aws_api_gateway_method_response.options[each.key].status_code

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers"     = "'${local.cors_allow_headers}'"
    "method.response.header.Access-Control-Allow-Origin"      = "'*'"
    "method.response.header.Access-Control-Allow-Methods"     = "'${local.cors_allow_methods}'"
    "method.response.header.Access-Control-Allow-Credentials" = "'true'"
  }

  depends_on = [aws_api_gateway_integration.options]
}

# API Gateway के 401 या 403 जैसे ऑथेंटिकेशन एरर में CORS हेडर जोड़ें।
# इससे ब्राउज़र CORS एरर की जगह HTTP स्टेटस दिखाता है।
resource "aws_api_gateway_gateway_response" "cors" {
  for_each = toset(["DEFAULT_4XX", "DEFAULT_5XX"])

  rest_api_id   = aws_api_gateway_rest_api.chatbot.id
  response_type = each.value

  response_parameters = {
    "gatewayresponse.header.Access-Control-Allow-Origin"  = "'*'"
    "gatewayresponse.header.Access-Control-Allow-Headers" = "'${local.cors_allow_headers}'"
  }

  # AWS का डिफ़ॉल्ट रिस्पॉन्स बॉडी टेम्पलेट स्पष्ट रूप से दें ताकि प्लान में बार-बार डिफ़ न आए।
  response_templates = {
    "application/json" = "{\"message\":$context.error.messageString}"
  }
}

# ---------- डिप्लॉयमेंट और स्टेज ----------
resource "aws_api_gateway_deployment" "chatbot" {
  rest_api_id = aws_api_gateway_rest_api.chatbot.id

  # API की परिभाषा बदले तो नया डिप्लॉयमेंट बनाएँ।
  # यहाँ की कोई वैल्यू बदलने पर प्लान डिप्लॉयमेंट का रिप्लेसमेंट दिखाता है।
  triggers = {
    redeployment = sha1(jsonencode([
      aws_api_gateway_resource.chat.id,
      aws_api_gateway_authorizer.cognito.id,
      aws_api_gateway_authorizer.cognito.provider_arns,
      aws_api_gateway_method.chat_post.id,
      aws_api_gateway_method.chat_post.authorization,
      aws_api_gateway_integration.chat_post.id,
      aws_api_gateway_integration.chat_post.uri,
      [for m in aws_api_gateway_method.options : m.id],
      [for i in aws_api_gateway_integration.options : i.id],
      [for r in aws_api_gateway_integration_response.options : r.response_parameters],
      [for g in aws_api_gateway_gateway_response.cors : g.response_parameters],
    ]))
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_api_gateway_stage" "prod" {
  rest_api_id   = aws_api_gateway_rest_api.chatbot.id
  deployment_id = aws_api_gateway_deployment.chatbot.id
  stage_name    = "prod"
}
