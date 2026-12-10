# ------------------------------------------------------------
# ऑथेंटिकेशन: Amazon Cognito यूज़र पूल
# ------------------------------------------------------------
resource "aws_cognito_user_pool" "chatbot" {
  name = "${var.project_name}-user-pool"

  # साइन-इन के लिए ईमेल पते इस्तेमाल करें।
  username_attributes      = ["email"]
  auto_verified_attributes = ["email"]

  # सेल्फ़-साइन-अप बंद करें।
  # aws_cognito_user से सिर्फ़ allowed_emails वाले पतों के यूज़र बनाएँ।
  admin_create_user_config {
    allow_admin_create_user_only = true

    # आमंत्रण ईमेल (अस्थायी पासवर्ड डिफ़ॉल्ट रूप से सात दिन में एक्सपायर होता है)
    invite_message_template {
      email_subject = "simplechat: temporary password"
      email_message = "Your username is {username} and temporary password is {####}"
      sms_message   = "Your username is {username} and temporary password is {####}"
    }
  }

  password_policy {
    minimum_length    = 8
    require_lowercase = true
    require_uppercase = true
    require_numbers   = true
    require_symbols   = false
  }

  # जब साइन-इन नाम वाला ईमेल पता बदले,
  # तो नया पता वेरिफ़ाई होने तक पुराना पता सक्रिय रखें।
  user_attribute_update_settings {
    attributes_require_verification_before_update = ["email"]
  }

  account_recovery_setting {
    recovery_mechanism {
      name     = "verified_email"
      priority = 1
    }
  }

  verification_message_template {
    default_email_option = "CONFIRM_WITH_CODE"
    email_subject        = "Verify your new account"
    email_message        = "The verification code to your new account is {####}"
  }

  schema {
    name                = "email"
    attribute_data_type = "String"
    required            = true
    mutable             = true

    string_attribute_constraints {
      min_length = 0
      max_length = 2048
    }
  }
}

# साइन-इन के लिए अनुमत यूज़र (terraform.tfvars में allowed_emails)
# Cognito नए यूज़र को अस्थायी पासवर्ड के साथ आमंत्रण भेजता है।
# पहली बार साइन-इन करते समय यूज़र नया पासवर्ड तय करता है।
# Terraform को पासवर्ड न दें, क्योंकि वे स्टेट में सादे टेक्स्ट के रूप में सेव हो जाएँगे।
resource "aws_cognito_user" "allowed" {
  count = length(var.allowed_emails)

  user_pool_id             = aws_cognito_user_pool.chatbot.id
  username                 = var.allowed_emails[count.index]
  desired_delivery_mediums = ["EMAIL"]

  attributes = {
    email          = var.allowed_emails[count.index]
    email_verified = true
  }
}

resource "aws_cognito_user_pool_client" "chatbot" {
  name         = "${var.project_name}-client"
  user_pool_id = aws_cognito_user_pool.chatbot.id

  generate_secret = false # ब्राउज़र क्लाइंट (SPA) में क्लाइंट सीक्रेट इस्तेमाल नहीं होता।

  # फ़्रंटएंड Amplify और SRP से साइन-इन करता है।
  # डायरेक्ट पासवर्ड ऑथेंटिकेशन (USER_PASSWORD_AUTH) बंद रखें।
  # Cognito Hosted UI और OAuth इस्तेमाल नहीं होते।
  explicit_auth_flows = [
    "ALLOW_USER_SRP_AUTH",
    "ALLOW_REFRESH_TOKEN_AUTH",
  ]
  supported_identity_providers = ["COGNITO"]

  # साइन-इन विफल हो तो यूज़र मौजूद है या नहीं, यह न बताएँ।
  # इससे बाहरी लोग पता नहीं लगा सकते कि कौन से ईमेल पते रजिस्टर हैं।
  prevent_user_existence_errors = "ENABLED"

  # Cognito के लिए email ज़रूरी है। इसे लिखे जा सकने वाले एट्रिब्यूट में रखें।
  # user_attribute_update_settings तय करता है कि इस एट्रिब्यूट में बदलाव कैसे होगा।
  read_attributes  = ["email", "email_verified", "name", "phone_number"]
  write_attributes = ["email", "name", "phone_number"]
}
