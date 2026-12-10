provider "aws" {
  region = var.aws_region

  # Terraform को गलती से किसी दूसरे खाते में संसाधन डिप्लॉय करने से रोकें।
  # अगर terraform.tfvars में आपका AWS खाता ID है, तो Terraform
  # दूसरे खाते के क्रेडेंशियल से plan और apply नहीं चलने देता।
  allowed_account_ids = var.allowed_account_ids

  # इस प्रोवाइडर के बनाए सभी संसाधनों के टैग
  default_tags {
    tags = {
      Project     = var.project_name
      Environment = "Dev"
      ManagedBy   = "Terraform"
    }
  }
}

# डिप्लॉयमेंट खाते और रीजन के डेटा सोर्स
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
