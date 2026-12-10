#!/usr/bin/env bash
# ------------------------------------------------------------
# अभ्यास के बाद क्लीनअप में Terraform स्टेट वाला S3 बकेट हटाएँ।
#
# इस्तेमाल (रिपॉज़िटरी की रूट से चलाएँ):
#   ./scripts/delete-state-bucket.sh
#
# - पहले terraform destroy चलाएँ।
#   स्टेट में प्रबंधित संसाधन बाकी हों तो स्क्रिप्ट बिना कुछ हटाए बंद हो जाती है।
# - बकेट के सभी वर्शन हमेशा के लिए हट जाते हैं।
# ------------------------------------------------------------
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TF_DIR="${SCRIPT_DIR}/../terraform"

REGION="${AWS_REGION:-us-east-1}"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
BUCKET="${STATE_BUCKET:-simplechat-tfstate-${ACCOUNT_ID}-${REGION}}"

echo "AWS खाता : ${ACCOUNT_ID}"
echo "स्टेट बकेट : ${BUCKET}"
echo

if ! aws s3api head-bucket --bucket "${BUCKET}" --expected-bucket-owner "${ACCOUNT_ID}" >/dev/null 2>&1; then
  echo "बकेट नहीं मिला। हटाने के लिए कुछ नहीं है।"
  exit 0
fi

# जाँचें कि स्टेट में प्रबंधित संसाधन बाकी हैं या नहीं।
if [ -z "${SKIP_STATE_CHECK:-}" ]; then
  REMAINING="$(terraform -chdir="${TF_DIR}" state list 2>/dev/null || echo "__ERROR__")"
  if [ "${REMAINING}" = "__ERROR__" ]; then
    echo "terraform state list नहीं चला सके।"
    echo "terraform डायरेक्टरी में terraform init -backend-config=backend.hcl चलाकर फिर कोशिश करें।"
    exit 1
  fi
  if [ -n "${REMAINING}" ]; then
    echo "स्टेट में अभी संसाधन हैं। पहले terraform destroy चलाएँ:"
    echo "${REMAINING}"
    exit 1
  fi
  echo "स्टेट में कोई प्रबंधित संसाधन नहीं है।"
fi

read -r -p "हटाने के लिए बकेट का नाम दें: " ANSWER
if [ "${ANSWER}" != "${BUCKET}" ]; then
  echo "नाम मेल नहीं खाया, इसलिए काम रद्द हुआ।"
  exit 1
fi

# पहले सभी वर्शन और डिलीट मार्कर हटाएँ, फिर बकेट हटाएँ।
for KIND in Versions DeleteMarkers; do
  while :; do
    COUNT="$(aws s3api list-object-versions --bucket "${BUCKET}" --max-items 500 \
      --query "length(${KIND} || \`[]\`)" --output text)"
    [ "${COUNT}" = "0" ] && break
    aws s3api delete-objects --bucket "${BUCKET}" --delete "$(aws s3api list-object-versions \
      --bucket "${BUCKET}" --max-items 500 \
      --query "{Objects: ${KIND}[].{Key: Key, VersionId: VersionId}, Quiet: \`true\`}" --output json)" >/dev/null
    echo "${KIND}: ${COUNT} आइटम हटाए।"
  done
done

aws s3api delete-bucket --bucket "${BUCKET}" --region "${REGION}"
rm -f "${TF_DIR}/backend.hcl"
echo "बकेट ${BUCKET} हटाया गया।"
