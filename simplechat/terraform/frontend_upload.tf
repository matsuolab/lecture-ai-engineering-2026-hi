# ------------------------------------------------------------
# फ़्रंटएंड फ़ाइलें अपलोड करें।
#   पहले frontend/ में npm run build चलाकर frontend/build बनाएँ।
# ------------------------------------------------------------
locals {
  frontend_build_dir = "${path.module}/../frontend/build"
  index_html_path    = "${local.frontend_build_dir}/index.html"

  # index.html और config.js को अलग रखें और बाकी बिल्ड फ़ाइलों की सूची बनाएँ।
  frontend_files = setsubtract(fileset(local.frontend_build_dir, "**"), ["index.html", "config.js"])

  # फ़ाइल एक्सटेंशन से Content-Type तय करें।
  content_types = {
    html  = "text/html"
    js    = "application/javascript"
    css   = "text/css"
    json  = "application/json"
    map   = "application/json"
    txt   = "text/plain"
    ico   = "image/x-icon"
    png   = "image/png"
    jpg   = "image/jpeg"
    jpeg  = "image/jpeg"
    gif   = "image/gif"
    svg   = "image/svg+xml"
    webp  = "image/webp"
    woff  = "font/woff"
    woff2 = "font/woff2"
  }
}

# बिल्ड किए गए JS और CSS को सामान्य रूप से कैश करें, क्योंकि उनके फ़ाइल नाम में हैश है।
resource "aws_s3_object" "frontend" {
  for_each = local.frontend_files

  bucket       = aws_s3_bucket.website.id
  key          = each.value
  source       = "${local.frontend_build_dir}/${each.value}"
  etag         = filemd5("${local.frontend_build_dir}/${each.value}")
  content_type = lookup(local.content_types, lower(element(split(".", each.value), length(split(".", each.value)) - 1)), "application/octet-stream")
}

# index.html अपलोड करने से पहले config.js लोड करने के लिए script टैग जोड़ें।
resource "aws_s3_object" "index_html" {
  bucket        = aws_s3_bucket.website.id
  key           = "index.html"
  content_type  = "text/html"
  cache_control = "no-cache" # दोबारा डिप्लॉय करने के तुरंत बाद अपडेट किया पेज सर्व करें।

  content = fileexists(local.index_html_path) ? replace(
    file(local.index_html_path),
    "</head>",
    "<script src=\"/config.js\"></script></head>",
  ) : ""

  lifecycle {
    precondition {
      condition     = fileexists(local.index_html_path)
      error_message = "frontend/build/index.html नहीं मिला। Terraform से पहले फ़्रंटएंड बिल्ड करें।"
    }
  }
}

# config.js, API URL और Cognito ID फ़्रंटएंड को देती है।
resource "aws_s3_object" "config_js" {
  bucket        = aws_s3_bucket.website.id
  key           = "config.js"
  content_type  = "application/javascript"
  cache_control = "no-cache"

  content = templatefile("${path.module}/templates/config.js.tftpl", {
    api_endpoint        = local.chat_api_endpoint
    user_pool_id        = aws_cognito_user_pool.chatbot.id
    user_pool_client_id = aws_cognito_user_pool_client.chatbot.id
    region              = data.aws_region.current.region
  })
}
