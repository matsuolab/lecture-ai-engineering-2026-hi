# simplechat — Bedrock चैट ऐप (लेक्चर 07)

ऐप के संसाधन Terraform तय करता है और पहुँच के लिए Cognito साइन-इन चाहिए। [अभ्यास और होमवर्क](../lectures/07/problem.md) देखें।

## आर्किटेक्चर

![आर्किटेक्चर](architecture.png)

CloudFront, S3 से `index.html`, JavaScript और `config.js` देता है। Cognito `allowed_emails` के उपयोगकर्ता बनाकर अस्थायी पासवर्ड भेजता है। इंटरफ़ेस `POST /chat` को टोकन देता है। API Gateway उसे जाँचकर Lambda को कॉल करता है। Lambda Bedrock से जवाब लेती है और CloudWatch में लॉग लिखती है। Terraform API और Cognito पहचान का कॉन्फ़िग बनाता है।

## फ़ाइलें

```text
simplechat/
├── architecture.png
├── frontend/
├── lambda/
│   └── index.py
├── scripts/
│   ├── setup-state-bucket.sh
│   └── delete-state-bucket.sh
└── terraform/
    ├── versions.tf
    ├── providers.tf
    ├── variables.tf
    ├── terraform.tfvars.example
    ├── backend.hcl.example
    ├── cognito.tf
    ├── frontend_hosting.tf
    ├── frontend_upload.tf
    ├── lambda.tf
    ├── api_gateway.tf
    ├── outputs.tf
    ├── templates/config.js.tftpl
    └── .terraform.lock.hcl
```

## सेटिंग

`aws_region` का डिफ़ॉल्ट `us-east-1` है। `allowed_account_ids` में अपना खाता रखें। `allowed_emails` ज़रूरी है और `@example.com` स्वीकार नहीं है। दूसरी डिप्लॉयमेंट के लिए `project_name` को `simplechat` से बदलें। `model_id` Nova Lite है। `shared_bedrock_role_arn` [अस्थायी भूमिका](../lectures/07/problem.md#shared-bedrock) है। Lambda का टाइमआउट 30 सेकंड है और लॉग सात दिन रहते हैं।

## कमांड

AWS में साइन-इन करके रूट से शुरू करें। प्लान पढ़ने और लागू करने से पहले `terraform.tfvars` बदलें।

```bash
aws sts get-caller-identity

./simplechat/scripts/setup-state-bucket.sh

(cd simplechat/frontend && npm ci && npm run build)

cd simplechat/terraform
cp terraform.tfvars.example terraform.tfvars
terraform init -backend-config=backend.hcl
terraform fmt -check
terraform validate
terraform plan -out=day7.tfplan
terraform apply day7.tfplan
terraform output

```

ऐप के संसाधन हटाने के बाद स्टेट बकेट हटाएँ। Codespaces रोकने भर से AWS शुल्क नहीं रुकते।

```bash
terraform plan -destroy
terraform destroy
cd ../..
./simplechat/scripts/delete-state-bucket.sh
```

## स्टेट

S3 बकेट वर्ज़निंग, एन्क्रिप्शन और HTTPS के साथ `simplechat/terraform.tfstate` रखता है। सार्वजनिक पहुँच बंद है। स्टेट और प्लान Git में न रखें और स्टेट हाथ से न बदलें। `terraform.tfstate.tflock` एक साथ बदलाव रोकता है। स्क्रिप्ट गैर-एन्क्रिप्टेड HTTP अनुरोध भी रोकती है।

## समस्या समाधान

`cloudfront_url` जाँचें। 401/403 पर Cognito टोकन, 400 पर `error` व अनुरोध (अधिकतम 4000 वर्ण), 500 पर Lambda का `Error:`, अनुमति और मॉडल देखें। टाइमआउट पर Lambda और मॉडल की गति जाँचें।

### Lambda लॉग

```bash
cd simplechat/terraform
aws logs tail "/aws/lambda/$(terraform output -raw chat_lambda_function_name)" --since 10m
aws logs tail "/aws/lambda/$(terraform output -raw chat_lambda_function_name)" --follow
```

### API Gateway टेस्ट

अपने खाते में **API Gateway → simplechat-api → /chat → POST → Test** खोलें। ये हेडर और बॉडी डालें:

```text
Content-Type: application/json
```

```json
{
  "message": "Tell me about AI and Machine learning",
  "conversationHistory": []
}
```

### Lambda टेस्ट

`simplechat-chat` का **Test** टैब खोलकर यह इवेंट दें:

```json
{
  "body": "{\"message\":\"मोमोतारो की कहानी तीन पंक्तियों में बताएँ।\",\"conversationHistory\":[]}",
  "resource": "/chat",
  "path": "/chat",
  "httpMethod": "POST",
  "headers": {
    "Content-Type": "application/json"
  }
}
```

या `simplechat/terraform` से चलाएँ:

```bash
aws lambda invoke \
  --function-name "$(terraform output -raw chat_lambda_function_name)" \
  --cli-binary-format raw-in-base64-out \
  --payload '{"body":"{\"message\":\"मोमोतारो की कहानी तीन पंक्तियों में बताएँ।\",\"conversationHistory\":[]}"}' \
  response.json && cat response.json
```

### साइन-इन में दिक्कत

ईमेल को `allowed_emails` में जाँचें। अस्थायी पासवर्ड समाप्त हो गया हो तो मौजूदा उपयोगकर्ता को आमंत्रण फिर भेजें:

```bash
aws cognito-idp admin-create-user --user-pool-id "$(terraform output -raw user_pool_id)" \
  --username "YOUR_EMAIL" --message-action RESEND
```

### स्टेट लॉक

Terraform चल रहा हो तो इंतज़ार करें। प्रक्रिया बीच में रुकी हो और दूसरी कोई प्रक्रिया न चल रही हो, तभी दिखाई दिया लॉक ID हटाएँ:

```bash
terraform force-unlock "LOCK_ID"
```
