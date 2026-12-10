variable "aws_region" {
  description = "डिप्लॉयमेंट का AWS रीजन"
  type        = string
  default     = "us-east-1"
}

variable "allowed_account_ids" {
  description = "डिप्लॉयमेंट के लिए अनुमत AWS खाता ID की सूची। null देने से पाबंदी हटती है।"
  type        = list(string)
  default     = null
}

variable "allowed_emails" {
  description = "साइन-इन के लिए अनुमत ईमेल पते। बाकी पतों से साइन-अप या साइन-इन नहीं हो सकता।"
  type        = list(string)

  validation {
    condition     = length(var.allowed_emails) > 0
    error_message = "allowed_emails में साइन-इन का कम से कम एक ईमेल दें।"
  }

  validation {
    condition     = alltrue([for e in var.allowed_emails : can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", e))])
    error_message = "allowed_emails में सही ईमेल दें, जैसे name@example.ac.jp।"
  }

  validation {
    condition     = alltrue([for e in var.allowed_emails : !endswith(lower(e), "@example.com")])
    error_message = "allowed_emails में उदाहरण (@example.com) की जगह अपना ईमेल दें।"
  }

  validation {
    condition     = length(distinct([for e in var.allowed_emails : lower(e)])) == length(var.allowed_emails)
    error_message = "allowed_emails से दोहराए गए ईमेल हटाएँ।"
  }
}

variable "project_name" {
  description = "संसाधनों के नाम के प्रीफ़िक्स और टैग के लिए प्रोजेक्ट का नाम (छोटे ASCII अक्षर, अंक और हाइफ़न)"
  type        = string
  default     = "simplechat"

  validation {
    condition     = can(regex("^[a-z0-9-]{3,20}$", var.project_name))
    error_message = "project_name में 3 से 20 छोटे अंग्रेज़ी अक्षर, अंक या हाइफ़न रखें।"
  }
}

variable "model_id" {
  description = "Lambda जिस Bedrock मॉडल को कॉल करती है उसका ID (इन्फ़रेंस प्रोफ़ाइल ID)"
  type        = string
  default     = "us.amazon.nova-lite-v1:0"
}

# लेक्चर 07 के लिए अस्थायी व्यवस्था। फ़ाइनल प्रोजेक्ट में इसका इस्तेमाल न करें।
# होमवर्क की समय-सीमा के बाद साझा भूमिका हटा दी जाती है।
variable "shared_bedrock_role_arn" {
  description = "इस खाते में Bedrock उपलब्ध न होने पर Lambda की साझा Bedrock भूमिका (खाली रखने से बंद रहती है)"
  type        = string
  default     = "arn:aws:iam::801829805030:role/simplechat-shared-bedrock"
}

variable "lambda_timeout_seconds" {
  description = "चैट Lambda की टाइमआउट अवधि सेकंड में"
  type        = number
  default     = 30
}

variable "log_retention_days" {
  description = "CloudWatch Logs में Lambda लॉग रखने की अवधि दिनों में"
  type        = number
  default     = 7
}
