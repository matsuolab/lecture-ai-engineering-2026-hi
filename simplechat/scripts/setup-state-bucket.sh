#!/usr/bin/env bash
# ------------------------------------------------------------
# Terraform स्टेट का S3 बकेट बनाएँ और terraform/backend.hcl लिखें।
#
# इस्तेमाल (रिपॉज़िटरी की रूट से चलाएँ):
#   ./scripts/setup-state-bucket.sh
#
# - बकेट पहले से हो तो उसे दोबारा इस्तेमाल करें, उसकी सेटिंग जाँचें और backend.hcl लिखें।
#   नए Codespace में काम फिर शुरू करते समय स्क्रिप्ट दोबारा चलाएँ।
# - AWS_REGION एनवायरनमेंट वैरिएबल इस्तेमाल करें। डिफ़ॉल्ट us-east-1 है।
# ------------------------------------------------------------
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TF_DIR="${SCRIPT_DIR}/../terraform"

REGION="${AWS_REGION:-us-east-1}"
STATE_KEY="simplechat/terraform.tfstate"

ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
CALLER_ARN="$(aws sts get-caller-identity --query Arn --output text)"
BUCKET="${STATE_BUCKET:-simplechat-tfstate-${ACCOUNT_ID}-${REGION}}"

# ARN के अंत में SSO सत्र का नाम छिपाएँ, क्योंकि उसमें ईमेल पता हो सकता है।
CALLER_ROLE="${CALLER_ARN}"
if [[ "${CALLER_ARN}" == *":assumed-role/"*/* ]]; then
  CALLER_ROLE="${CALLER_ARN%/*}/(सत्र का नाम छिपाया गया)"
fi

echo "AWS खाता : ${ACCOUNT_ID}"
echo "एक्ज़ीक्यूशन भूमिका     : ${CALLER_ROLE}"
echo "रीजन     : ${REGION}"
echo "स्टेट बकेट : ${BUCKET}"
echo

if aws s3api head-bucket --bucket "${BUCKET}" --expected-bucket-owner "${ACCOUNT_ID}" >/dev/null 2>&1; then
  echo "बकेट पहले से है। उसकी सेटिंग जाँची जा रही है।"
else
  echo "बकेट बनाया जा रहा है।"
  if [ "${REGION}" = "us-east-1" ]; then
    aws s3api create-bucket --bucket "${BUCKET}" --region "${REGION}" >/dev/null
  else
    aws s3api create-bucket --bucket "${BUCKET}" --region "${REGION}" \
      --create-bucket-configuration "LocationConstraint=${REGION}" >/dev/null
  fi
  aws s3api wait bucket-exists --bucket "${BUCKET}" --expected-bucket-owner "${ACCOUNT_ID}"
fi

# पब्लिक एक्सेस रोकें।
aws s3api put-public-access-block --bucket "${BUCKET}" \
  --public-access-block-configuration \
  "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"

# वर्शनिंग चालू करें ताकि स्टेट गलती से बिगड़े तो पिछला वर्शन वापस ला सकें।
aws s3api put-bucket-versioning --bucket "${BUCKET}" \
  --versioning-configuration Status=Enabled

# स्टोरेज में एन्क्रिप्शन (SSE-S3)
aws s3api put-bucket-encryption --bucket "${BUCKET}" \
  --server-side-encryption-configuration \
  '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"},"BucketKeyEnabled":true}]}'

# HTTPS ज़रूरी करें।
aws s3api put-bucket-policy --bucket "${BUCKET}" --policy "$(cat <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "DenyInsecureTransport",
      "Effect": "Deny",
      "Principal": "*",
      "Action": "s3:*",
      "Resource": ["arn:aws:s3:::${BUCKET}", "arn:aws:s3:::${BUCKET}/*"],
      "Condition": {"Bool": {"aws:SecureTransport": "false"}}
    }
  ]
}
EOF
)"

aws s3api put-bucket-tagging --bucket "${BUCKET}" \
  --tagging 'TagSet=[{Key=Project,Value=simplechat},{Key=Purpose,Value=terraform-state}]'

# Terraform की बैकएंड कॉन्फ़िगरेशन लिखें।
cat > "${TF_DIR}/backend.hcl" <<EOF
bucket       = "${BUCKET}"
key          = "${STATE_KEY}"
region       = "${REGION}"
encrypt      = true
use_lockfile = true
EOF

echo
echo "terraform/backend.hcl बन गई:"
cat "${TF_DIR}/backend.hcl"
echo
echo "terraform डायरेक्टरी में चलाएँ:"
echo "  terraform init -backend-config=backend.hcl"
