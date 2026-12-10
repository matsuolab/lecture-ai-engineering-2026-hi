# Terraform और क्लाउड संसाधन मैनेज करने वाले उसके प्रोवाइडर के वर्शन तय करें।
# चुने गए प्रोवाइडर वर्शन .terraform.lock.hcl में दर्ज होते हैं और Git से शेयर किए जाते हैं।
terraform {
  required_version = ">= 1.10.0, < 2.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.73"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.8"
    }
  }

  # स्टेट कॉन्फ़िगरेशन और असली संसाधनों का संबंध दर्ज करता है।
  # यह आपके AWS खाते के S3 बकेट में रहता है और Codespace हटाने पर भी बना रहता है।
  # बकेट और दूसरी वैल्यू backend.hcl में सेट करें, फिर इसे इस तरह लोड करें:
  #   terraform init -backend-config=backend.hcl
  # scripts/setup-state-bucket.sh, backend.hcl बनाती है।
  # use_lockfile = true एक साथ चलने वाले ऑपरेशन रोकने के लिए S3 लॉक फ़ाइल इस्तेमाल करता है।
  backend "s3" {}
}
