# लेक्चर 07 — AWS पर चैट ऐप की डिप्लॉयमेंट का अभ्यास और होमवर्क

## लक्ष्य

पाठ्यक्रम से मिले AWS खाते में Amazon Bedrock चैट ऐप Terraform से डिप्लॉय करें। लागू करने से पहले प्लान में खाता, संसाधन और अनुमतियाँ जाँचें। साइन-इन, जवाब और लॉग जाँचें, मासिक लागत का अनुमान लगाएँ और एक बदलाव, री-डिप्लॉयमेंट तथा क्लीनअप करें।

अपने fork के GitHub Codespaces में काम करें। दिए गए खाते में `aws sso login` से साइन इन करें। अभ्यास में Bedrock इस्तेमाल होता है। उन्नत 1 में लेक्चर 01 की Gemini API कुंजी इस्तेमाल कर सकते हैं।

## ऐप और फ़ाइलें

[simplechat](../../simplechat/) में साइन-इन आवश्यक है। [आर्किटेक्चर](../../simplechat/architecture.png) और [README](../../simplechat/README.md) देखें।

| काम | सेवा | परिभाषा |
|---|---|---|
| वेब इंटरफ़ेस पहुँचाना | CloudFront | `frontend_hosting.tf` |
| वेब फ़ाइलें रखना | S3 | `frontend_hosting.tf`, `frontend_upload.tf` |
| प्रमाणीकरण | Cognito | `cognito.tf` |
| API का प्रवेश | API Gateway | `api_gateway.tf` |
| अनुरोध प्रोसेस करना | Lambda (Python) | `lambda.tf`, `simplechat/lambda/index.py` |
| जवाब | Bedrock (Amazon Nova Lite) | मॉडल और अनुमतियाँ `lambda.tf` में |
| लॉग | CloudWatch Logs | `lambda.tf` |

परिभाषाएँ [simplechat/terraform](../../simplechat/terraform/) में हैं। अभ्यास में केवल `terraform.tfvars` बदलें, जिसे [उदाहरण](../../simplechat/terraform/terraform.tfvars.example) से कॉपी करेंगे। STEP 2 में [स्टेट बकेट बनाने की स्क्रिप्ट](../../simplechat/scripts/setup-state-bucket.sh) चलाएँ और [React फ़्रंटएंड](../../simplechat/frontend/) को Vite से बिल्ड करें। क्लीनअप में [बकेट हटाने की स्क्रिप्ट](../../simplechat/scripts/delete-state-bucket.sh) चलेगी।

## लागत और क्लीनअप

Codespaces बंद करने या हटाने के बाद भी AWS संसाधनों की लागत जारी रहती है। अभ्यास और होमवर्क जमा करके AWS का काम पूरा होने पर [क्लीनअप](#cleanup) करें। समय सीमा के बाद जारी रखना हो तो `answer.md` में क्लीनअप की तय तारीख लिखें और बाद में उसे अपडेट करें। S3 में स्टेट रखने से [नए Codespace में काम जारी रख सकते हैं](#new-codespace)।

## अभ्यास (30 मिनट)

तैयारी से STEP 6 तक लगभग 26 मिनट लगते हैं। तैयारी क्लास से पहले कर सकते हैं।

### तैयारी — lec07 बनाएँ और कंटेनर दोबारा बनाएँ (5 मिनट)

1. अपने fork में अपडेट उपलब्ध हो तो **Sync fork → Update branch** चुनें।
2. टर्मिनल में चलाएँ:

```bash
git switch main
git pull --no-rebase
git switch -c lec07
```

3. ऊपर की खोज में **Codespaces: Rebuild Container** चलाएँ और **Rebuild** चुनें। इसमें कुछ मिनट लगते हैं और फ़ाइलें रहती हैं।
4. जुड़ने के बाद ब्रांच और टूल के वर्ज़न जाँचें:

```bash
git branch --show-current
terraform version
aws --version
node --version
```

ब्रांच मौजूद हो या अभी `main` पर हों तो `git switch lec07` इस्तेमाल करें। Terraform न मिले तो कंटेनर फिर बनाएँ या नया Codespace लें। पिछली ब्रांच के बदलाव पहले commit करें। pull में टकराव हो तो `git merge --abort` के बाद नीचे का तरीका अपनाएँ।

#### पिछला काम अधूरा हो तो

इस भाषा के `lec07-start` टैग से शुरू करें और तैयारी के तीसरे बिंदु के अनुसार कंटेनर बनाएँ। Sync fork टकराव में भी यही करें। अपने commits बचाने के लिए **Discard commits** न चुनें। `-f` स्थानीय टैग को अपडेट करता है।

```bash
git fetch -f https://github.com/matsuolab/lecture-ai-engineering-2026-hi.git tag lec07-start
git switch -c lec07 lec07-start
```

### STEP 1 — AWS में साइन इन करें और खाता जाँचें (3 मिनट)

पहली बार डिवाइस कोड से प्रोफ़ाइल बनाएँ:

```bash
aws configure sso --use-device-code
```

| सवाल | मान |
|---|---|
| SSO session name | `aie-sso` |
| SSO start URL | `https://d-9567b5c296.awsapps.com/start` |
| SSO region | `ap-northeast-1` |
| SSO registration scopes | `sso:account:access` के लिए Enter दबाएँ |
| Default client Region | `us-east-1` |
| CLI default output format | `json` |
| Profile name | `lecture-practical-ai-engineering` |

दिखने वाला URL खोलें, कोड को अनुमति दें और आगे बढ़ें। CLI दिए गए खाते और `Student` भूमिका को अपने-आप चुनती है। SSO टोक्यो में है और ऐप नॉर्दर्न वर्जीनिया में बनेगा। अगली बार या सत्र समाप्त होने पर:

```bash
aws sso login --use-device-code --profile lecture-practical-ai-engineering
```

हर नए टर्मिनल में प्रोफ़ाइल चुनें:

```bash
export AWS_PROFILE=lecture-practical-ai-engineering
aws sts get-caller-identity
```

देखें कि `Account` दिए खाते से मेल खाता है और `Arn` में `AWSReservedSSO_Student_` है। ARN में आपका ईमेल है, इसलिए आउटपुट को चैट या जमा किए गए काम में न डालें। Bedrock जाँचें:

```bash
aws bedrock-runtime converse \
  --model-id us.amazon.nova-lite-v1:0 \
  --messages '[{"role":"user","content":[{"text":"Hello"}]}]' \
  --query 'output.message.content[0].text' --output text
```

जवाब की एक पंक्ति सफलता दिखाती है। खाता जाँच के चलते `AccessDeniedException` या दैनिक टोकन सीमा के चलते `ThrottlingException` मिले तो STEP 2 पर जाएँ। [साझा Bedrock](#shared-bedrock) देखें।

### STEP 2 — स्टेट स्टोरेज तैयार करें और फ़्रंटएंड बिल्ड करें (3 मिनट)

स्क्रिप्ट रिपॉज़िटरी की रूट से चलाएँ। STEP 1 वाला खाता और बनी हुई `terraform/backend.hcl` जाँचें।

```bash
./simplechat/scripts/setup-state-bucket.sh
```

```bash
cd simplechat/frontend
npm ci
npm run build
cd ../terraform
```

`simplechat-tfstate-<account-id>-<region>` बकेट में सार्वजनिक पहुँच बंद रहती है तथा वर्ज़निंग और एन्क्रिप्शन चालू रहते हैं। बकेट मौजूद है तो वही इस्तेमाल होता है। S3 स्टेट Codespace हटने पर भी रहता है और संसाधनों को प्रबंधित व हटाने के लिए ज़रूरी है। Git खाते की ID वाली `backend.hcl` को अनदेखा करता है। बिल्ड `simplechat/frontend/build/` में बनता है।

### STEP 3 — Terraform प्लान पढ़ें (3 मिनट)

`simplechat/terraform` में उदाहरण कॉपी करें:

```bash
cp terraform.tfvars.example terraform.tfvars
```

`allowed_account_ids` का कमेंट हटाकर अपना खाता डालें ताकि दूसरे खाते पर Terraform रुक जाए। `allowed_emails` में `you@example.com` की जगह अपना ईमेल डालें। केवल सूची के पते साइन इन कर सकते हैं। इंटरफ़ेस से साइन-अप बंद है।

```hcl
allowed_account_ids = ["123456789012"]
allowed_emails      = ["your-name@example.ac.jp"]
```

S3 बैकएंड आरंभ करें और लॉकफ़ाइल में तय प्रदाता इंस्टॉल करें। सही फ़ॉर्मैट पर `fmt -check` कुछ नहीं दिखाता। कॉन्फ़िगरेशन जाँचें और प्लान सहेजें:

```bash
terraform init -backend-config=backend.hcl
terraform fmt -check
terraform validate
terraform plan -out=day7.tfplan
```

एक ईमेल पर `Plan: 36 to add, 0 to change, 0 to destroy.` आना चाहिए। हर अतिरिक्त ईमेल से एक संसाधन जुड़ता है। CloudFront, Cognito पूल और उपयोगकर्ता तथा Lambda देखें। `aws_iam_role_policy.chat_lambda_bedrock` में `bedrock:InvokeModel`, `bedrock:InvokeModelWithResponseStream` और [साझा भूमिका](#shared-bedrock) के लिए `sts:AssumeRole` जाँचें। अनपेक्षित हटाव, प्रतिस्थापन, ज़रूरत से बड़ी अनुमति या गलत खाता दिखे तो रुकें।

5. खाते की ID और ईमेल छिपाकर सहेजा हुआ प्लान दिखाएँ:

```bash
terraform show -no-color day7.tfplan | sed -E 's/[0-9]{12}/<ACCOUNT_ID>/g; s/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+/<EMAIL>/g'
```

अभ्यास या होमवर्क में प्लान के लिए इसी आउटपुट का इस्तेमाल करें जिसमें ID और ईमेल छिपाए जाते हैं। चिपकाने से पहले जाँचें। अभ्यास में `# aws_lambda_function.chat will be created` से उसकी बंद होने वाली ब्रैस तक ही कॉपी करें। फ़ंक्शन नाम, रनटाइम, `MODEL_ID`, `SHARED_BEDROCK_ROLE_ARN` और टाइमआउट देखें।

### STEP 4 — प्लान लागू करें और सार्वजनिक URL पाएँ (5 मिनट)

```bash
terraform apply day7.tfplan
terraform output
```

एक उपयोगकर्ता पर `Apply complete! Resources: 36 added, 0 changed, 0 destroyed.` आना चाहिए। CloudFront में लगभग 3–5 मिनट लगते हैं। Cognito आमंत्रण भेजता है। अंतिम पंक्ति और `cloudfront_distribution_id` लिखें। `cloudfront_url` स्वयं खोलें और उसे रिपोर्ट में न डालें।

```text
api_gateway_url = "https://xxxxxxxxxx.execute-api.us-east-1.amazonaws.com/prod/"
aws_account_id = "123456789012"
aws_region = "us-east-1"
chat_api_endpoint = "https://xxxxxxxxxx.execute-api.us-east-1.amazonaws.com/prod/chat"
chat_lambda_function_name = "simplechat-chat"
cloudfront_distribution_id = "EXXXXXXXXXXXXX"
cloudfront_url = "https://dxxxxxxxxxxxxx.cloudfront.net"
model_id = "us.amazon.nova-lite-v1:0"
user_pool_client_id = "xxxxxxxxxxxxxxxxxxxxxxxxxx"
user_pool_id = "us-east-1_xxxxxxxxx"
website_bucket_name = "simplechat-web-xxxxxxxxxxxxxxxxxxxxxxxxxx"
```

सहेजा गया प्लान केवल पढ़े गए बदलाव लागू करता है। स्टेट बदल गया हो तो `Saved plan is stale` दिखता है।

### STEP 5 — साइन-इन, जवाब और लॉग जाँचें (5 मिनट)

1. `cloudfront_url` खोलें और **simplechat: temporary password** ईमेल देखें।
2. **Email** और **Password** में ईमेल और अस्थायी पासवर्ड देकर **Sign in** चुनें। कम से कम आठ वर्णों का नया पासवर्ड डालें और पुष्टि करें। उसमें बड़े अक्षर, छोटे अक्षर और अंक हों।
3. छोटा सवाल भेजें और जवाब जाँचें।
4. टर्मिनल में साइन-इन के बिना API जाँचें। API Gateway का Cognito ऑथराइज़र 401 लौटाता है। Lambda नहीं चलती।

```bash
curl -i -X POST "$(terraform output -raw chat_api_endpoint)" \
  -H 'Content-Type: application/json' \
  -d '{"message":"hello","conversationHistory":[]}'
```

साइन-इन वाले सवाल का Lambda लॉग देखें:

```bash
aws logs tail "/aws/lambda/$(terraform output -raw chat_lambda_function_name)" --since 10m \
  --filter-pattern '?"Using model" ?"Bedrock response" ?REPORT'
```

`answer.md` में सिर्फ़ दिखी हुई पंक्तियाँ डालें। `Using model:` मॉडल देता है, `Bedrock response:` में `usage` इनपुट और आउटपुट टोकन देता है और `REPORT` समय और मेमोरी देता है। ईमेल न मिले तो स्पैम देखें। अस्थायी पासवर्ड सात दिन में समाप्त होता है। दोबारा भेजने के लिए [समस्या समाधान](#troubleshooting) देखें। **Create Account** टैब उपलब्ध नहीं है।

### STEP 6 — परिणाम लिखकर जमा करें (2 मिनट)

STEP 3–5 के परिणाम [answer.md](answer.md) में लिखें। `git status` से देखें कि केवल वही फ़ाइल बदली है। Git `terraform.tfvars` और `backend.hcl` को अनदेखा करता है।

```bash
cd ../..
git status
git add lectures/07/answer.md
git commit -m "लेक्चर 07 अभ्यास"
git push -u origin lec07
```

अपने fork में `lec07` से `main` पर PR बनाएँ। अधूरा हो तो पूरा हिस्सा जमा करें और बाकी उसी ब्रांच पर push करें। [होमवर्क](#homework) के लिए संसाधन रखें।

<a id="cleanup"></a>

### क्लीनअप

जमा करने और AWS का काम पूरा होने पर ऐप और स्टेट हटाएँ। फिर से शुरू करने के लिए STEP 2 चाहिए। परिणाम दर्ज और push करें। देर करनी हो तो तय तारीख लिखें, URL निजी रखें और जारी लागत का ध्यान रखें।

`yes` देने से पहले हटाने का प्लान देखें। CloudFront हटाने में 3–10 मिनट लग सकते हैं।

```bash
cd simplechat/terraform
terraform plan -destroy
terraform destroy
```

`Destroy complete!` दिखने पर (एक ईमेल वाले बेस ऐप में 36 संसाधन) स्टेट बकेट हटाएँ। स्क्रिप्ट बकेट का नाम माँगती है और स्टेट में संसाधन बचे हों तो रुक जाती है।

```bash
cd ../..
./simplechat/scripts/delete-state-bucket.sh
```

AWS कंसोल में अपने S3, CloudFront, Lambda, API Gateway, Cognito और CloudWatch Logs संसाधन जाँचें। Gemini सीक्रेट बनाया हो तो [बिंदु 4](#gemini) के अनुसार हटाएँ। **Stop Current Codespace** चुनें।

<a id="new-codespace"></a>

### नए Codespace से फिर शुरू करें

स्टेट S3 में रहता है। ज़रूरत हो तो SSO कॉन्फ़िगर करें, फिर रूट से चलाएँ:

```bash
aws sso login --use-device-code --profile lecture-practical-ai-engineering
export AWS_PROFILE=lecture-practical-ai-engineering
aws sts get-caller-identity
./simplechat/scripts/setup-state-bucket.sh
cd simplechat/frontend && npm ci && npm run build && cd ../terraform
cp terraform.tfvars.example terraform.tfvars
terraform init -backend-config=backend.hcl
terraform plan
```

पहले के खाते, ईमेल और मॉडल को `terraform.tfvars` में फिर डालें। उसके बाद प्लान बनाएँ। मान समान हों तो `No changes.` आएगा।

<a id="shared-bedrock"></a>

### साझा Bedrock

यह लेक्चर 07 के लिए अस्थायी है। होमवर्क की समय सीमा के बाद भूमिका हट जाती है। Lambda पहले आपका खाता आज़माती है। खाता सत्यापन के `AccessDeniedException` या दैनिक सीमा शून्य होने के `ThrottlingException` पर ही `shared_bedrock_role_arn` पर जाती है। चल रहा Lambda इंस्टेंस इसी भूमिका पर रहता है। लॉग फ़िल्टर में `?Switching` जोड़ें।

केवल Amazon Nova मॉडल जैसे `us.amazon.nova-lite-v1:0` और `us.amazon.nova-micro-v1:0` काम करते हैं। दूसरा मॉडल या भूमिका हट जाने पर 500 मिल सकता है। कोटा साझा है; लॉग में 429 पर रुककर फिर कोशिश करें। आगे के प्रोजेक्ट के लिए अपना Bedrock ज़रूरी है।

<a id="troubleshooting"></a>

### समस्या समाधान

मदद लेते समय खाता ID, ईमेल, टोकन और पासवर्ड छिपाएँ।

| लक्षण | उपाय |
|---|---|
| Terraform नहीं मिला | कंटेनर फिर बनाएँ |
| SSO समाप्त या credentials नहीं | साइन-इन फिर करें और `AWS_PROFILE` सेट करें |
| AWS account ID not allowed | STS खाते को `allowed_account_ids` से मिलाएँ |
| Backend initialization required | STEP 2 से `backend.hcl` बनाएँ और init करें |
| `frontend/build/index.html` नहीं मिला | फ़्रंटएंड बिल्ड करें |
| स्टेट लॉक | चल रही Terraform प्रक्रिया का इंतज़ार करें |
| आमंत्रण नहीं मिला या समाप्त | स्पैम देखें और README के अनुसार `admin-create-user` तथा `--message-action RESEND` चलाएँ |
| Incorrect username or password | ईमेल, पासवर्ड और अनुमति सूची जाँचें। बदलाव के बाद plan और apply करें |
| 500 | Lambda में `Error:`, मॉडल, अनुमति और साझा कोटा जाँचें |
| अनपेक्षित हटाव या प्रतिस्थापन | लागू न करें और `git diff` देखें |

अलग से API Gateway और Lambda जाँचने के लिए [simplechat README](../../simplechat/README.md) देखें।

<a id="homework"></a>

## होमवर्क — स्तर क्रम से करें

**बुनियादी → कार्यान्वयन → उन्नत 1 → उन्नत 2** के क्रम में करें और जितना हुआ हो उतना जमा करें। कार्यान्वयन और उन्नत 1 के बदलाव दर्ज करके अगला स्तर शुरू करने से पहले वापस करें। उन्नत 2 बुनियादी बेसलाइन से शुरू होता है। काम पूरा होने पर [क्लीनअप](#cleanup) करें।

### बुनियादी

STEP 5 पूरा करें। लॉग से समय, मॉडल, टोकन और अवधि लिखें। समझाएँ कि इंटरफ़ेस, API और साइन-अप का इस्तेमाल कौन कर सकता है। `terraform state list` से आर्किटेक्चर के हिस्सों को संसाधनों से जोड़ें। मासिक अनुमान लगाएँ, जैसे 100 उपयोगकर्ता × 10 सवाल × 20 दिन = 20,000। `usage` और [Bedrock की दरों](https://aws.amazon.com/bedrock/pricing/) से सवाल × (इनपुट टोकन × इनपुट दर + आउटपुट टोकन × आउटपुट दर) निकालें। हिस्ट्री से इनपुट बढ़ता है। मुफ़्त सीमा घटाने से पहले प्रोसेसिंग, स्टोरेज और ट्रैफ़िक जोड़ें।

### कार्यान्वयन

एक बदलाव करें और पहले और बाद में वही सवाल पूछें। Nova Micro वाले `model_id` से `MODEL_ID` बदलता है। `index.py` में `maxTokens` या `temperature` बदलने से `source_code_hash` बदलता है। इंटरफ़ेस का नया बिल्ड हैश वाली फ़ाइलें बदलता है और `index.html` अपडेट करता है। बकेट या डिस्ट्रिब्यूशन बदलने का प्लान दिखे तो रुकें। अन्य मॉडल के लिए अनुमति, API और लागत जाँचें।

```bash
cd simplechat/terraform
terraform plan -out=day7.tfplan
terraform apply day7.tfplan
```

कारण, छिपाए हुए प्लान, परिणाम और रोलबैक लिखें। `git diff` देखकर संबंधित फ़ाइलें वापस लें। `terraform.tfvars` हाथ से वापस करें। अगले स्तर से पहले प्लान पढ़कर लागू करें।

### उन्नत 1 — LLM का एंडपॉइंट बदलें

`simplechat/lambda/index.py` में `invoke_bedrock(...)` बदलें। कोड बदलने से पहले छोटा अनुरोध आज़माएँ, फिर री-डिप्लॉय करें। Gemini में `GEMINI_API_KEY` ले सकते हैं, या दूसरी API, या प्रमाणीकरण के साथ ngrok जैसे माध्यम से स्थानीय Ollama। प्रमाणीकरण, सीमा, लागत, मेमोरी और बंद करना जाँचें। URL/HTTPS (404), अनुमति (401/403), JSON (400/422), जवाब का आकार, 429 और टाइमआउट (Lambda 30 सेकंड, API Gateway 29 सेकंड) से समस्या पहचानें।

<a id="gemini"></a>

#### Gemini से जुड़ें

1. न्यूनतम अनुरोध भेजें:

```bash
curl -s "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent" \
  -H "x-goog-api-key: $GEMINI_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"contents":[{"role":"user","parts":[{"text":"मोमोतारो की कहानी तीन पंक्तियों में बताएँ।"}]}]}'
```

जवाब `candidates[0].content.parts[0].text` में और टोकन `usageMetadata` में हैं।
2. Gemini के लिए `generateContent` और `x-goog-api-key` लें। `messages` से `contents`, `content` से `parts`, और `assistant` से `model` में बदलें। फ़्रंटएंड का `conversationHistory` वैसा रहे। `generationConfig/maxOutputTokens` लें और उत्तर व टोकन मैप करें। `urllib.request` का इस्तेमाल कर सकते हैं। बाहरी लाइब्रेरी को Lambda के साथ पैक करें। `MODEL_ID` के लिए `model_id = "gemini-3.5-flash-lite"` रखें।
3. कुंजी Terraform के बाहर सहेजें। वैरिएबल या `aws_secretsmanager_secret_version` से कुंजी `sensitive = true` के बाद भी स्टेट में सादे टेक्स्ट में रहती है।

```bash
aws secretsmanager create-secret --name simplechat/gemini-api-key --secret-string "$GEMINI_API_KEY"
```

`lambda.tf` में `data "aws_secretsmanager_secret"` से सिर्फ़ मेटाडेटा पढ़ें। सिर्फ़ उसी सीक्रेट के लिए `secretsmanager:GetSecretValue` दें और उसका ARN एनवायरनमेंट में दें। boto3 के `get_secret_value(SecretId=...)["SecretString"]` से पढ़कर मेमोरी में रखें। लागू करने से पहले IAM और Lambda के बदलाव जाँचें। गैरज़रूरी Bedrock अनुमतियाँ हटा सकते हैं।

4. [क्लीनअप](#cleanup) के बाद सीक्रेट हटाएँ। Terraform इसे प्रबंधित नहीं करता। इसकी लागत लगभग USD 0.40 प्रति माह है।

```bash
aws secretsmanager delete-secret --secret-id simplechat/gemini-api-key --force-delete-without-recovery
```

कुंजी को कोड या Git में न रखें। अन्य उपयोगकर्ता आपका कोटा खर्च करते हैं। Gemini मुफ़्त योजना के अनुरोध सेवा सुधार में इस्तेमाल हो सकते हैं। व्यक्तिगत या गोपनीय डेटा न भेजें। 429 जैसे देखे गए दोष और सुधार का आधार लिखें।

<a id="restore-bedrock"></a>

#### उन्नत 2 से पहले Bedrock वापस करें

diff देखकर `simplechat/lambda/index.py`, `simplechat/terraform/lambda.tf` और अन्य बदलाव वापस करें। commit किया है तो `git restore --source=<commit> <file>` लें। `model_id = "us.amazon.nova-lite-v1:0"` हाथ से लौटाएँ। प्लान में Secrets Manager अनुमति का हटना और Lambda में बदलाव जाँचें। अलग संसाधन में अनुमति बनाई थी तो एक हटाव दिखेगा। लागू करके जवाब और `Using model:` जाँचें। नतीजा लिखें और अंतिम क्लीनअप में सीक्रेट हटाएँ।

<a id="blue-green"></a>

### उन्नत 2 — Blue/Green स्विच और रोलबैक

Green तैयार करते समय स्थिर Blue वर्ज़न चलाएँ। कैनरी कुछ अनुरोध Green को भेजता है। Lambda के निश्चित वर्ज़न और भारित `live` alias से फ़्रंटएंड बदले बिना स्विच और रोलबैक कर सकते हैं।

```text
ब्राउज़र → API Gateway → live alias ─┬→ वर्ज़न 1 (Blue) 90%
                                    └→ वर्ज़न 2 (Green) 10%
```

बुनियादी बेसलाइन लें। `simplechat/` में बदलाव न हों, Nova Lite हो और प्लान में `No changes.` आए। 2-2 से पहले 2-1 करें। हर चरण में `day7.tfplan` सहेजकर समीक्षा करें और वही फ़ाइल लागू करें। जमा करने के लिए STEP 3 का फ़िल्टर इस्तेमाल करें।

#### 2-1 — स्विच और रोलबैक खुद करें

1. `aws_lambda_function.chat` में `publish = true` जोड़ें। `lambda_alias.tf` बनाएँ। वैरिएबल `variables.tf` में और आउटपुट `outputs.tf` में जोड़ें। `api_gateway.tf` में `uri` को `aws_lambda_alias.live.invoke_arn` करें और `aws_lambda_permission.api_gateway` में `qualifier = aws_lambda_alias.live.name` जोड़ें।

```hcl
resource "aws_lambda_alias" "live" {
  name             = "live"
  function_name    = aws_lambda_function.chat.function_name
  function_version = coalesce(var.stable_version, aws_lambda_function.chat.version)

  # canary_weight शून्य से अधिक हो तभी नवीनतम वर्ज़न को ट्रैफ़िक दें।
  dynamic "routing_config" {
    for_each = var.canary_weight > 0 ? [1] : []
    content {
      additional_version_weights = {
        (aws_lambda_function.chat.version) = var.canary_weight
      }
    }
  }

  lifecycle {
    precondition {
      condition     = var.canary_weight == 0 || (var.stable_version != null && var.stable_version != aws_lambda_function.chat.version)
      error_message = "canary_weight शून्य से अधिक है तो stable_version में पुराना वर्ज़न दें।"
    }
  }
}
```

```hcl
variable "stable_version" {
  description = "live alias का मुख्य Blue वर्ज़न। null होने पर नवीनतम वर्ज़न चुना जाता है।"
  type        = string
  default     = null
}

variable "canary_weight" {
  description = "नवीनतम Green वर्ज़न को भेजा गया अनुपात, 0 से 1 के बीच (1 शामिल नहीं)।"
  type        = number
  default     = 0

  validation {
    condition     = var.canary_weight >= 0 && var.canary_weight < 1
    error_message = "canary_weight कम से कम 0 और 1 से कम होना चाहिए।"
  }
}

output "chat_lambda_latest_version" {
  value = aws_lambda_function.chat.version
}
```

3 नए, 3 बदलाव और प्रतिस्थापन से 2 हटाव अपेक्षित हैं। `terraform output chat_lambda_latest_version` और चैट जाँचें। अपने वास्तविक वर्ज़न नंबर लें। ठीक बाद में 500 आए तो अनुमति लागू होने के लिए 1–2 मिनट रुकें।

2. Green से पहले मानदंड लिखें, जैसे शून्य त्रुटि, Blue से अधिकतम दुगना समय और पूरे प्रासंगिक जवाब। तीन से कम नमूनों पर क्या करेंगे तय करें।
3. मौजूदा मॉडल लाइन बदलें और दो सेटिंग जोड़ें। `allowed_account_ids` रखें। दो मॉडल लाइन से `Attribute redefined` मिलेगा। दो बदलाव और शून्य नए या हटाए गए संसाधन अपेक्षित हैं।

```hcl
model_id       = "us.amazon.nova-micro-v1:0" # मौजूदा पंक्ति बदलें।
stable_version = "1"                         # बिंदु 1 में जाँचा गया नंबर इस्तेमाल करें।
canary_weight  = 0.1
```

4. 30 बार कॉल करके `ExecutedVersion` गिनें:

```bash
FN=$(terraform output -raw chat_lambda_function_name)
for i in $(seq 1 30); do
  aws lambda invoke --function-name "${FN}:live" \
    --cli-binary-format raw-in-base64-out \
    --payload '{"body":"{\"message\":\"Hello\",\"conversationHistory\":[]}"}' \
    --query ExecutedVersion --output text /dev/null
done | sort | uniq -c
```

```bash
aws logs tail "/aws/lambda/${FN}" --since 10m \
  --filter-pattern '?"Using model" ?"Bedrock response" ?REPORT ?Error'
```

लॉग में वर्ज़न, मॉडल और `REPORT Duration` की तुलना करें। `Init Duration` वाले कोल्ड स्टार्ट छोड़ें। 10% पर 30 में लगभग 1–6 Green आते हैं। कम हों तो फिर चलाएँ। मानदंड के आधार पर तय करें।

5. `stable_version = "2"` और `canary_weight = 0` रखें। alias बदलाव और `routing_config` हटना देखें। फिर पुष्टि करें कि सारे अनुरोध वर्ज़न 2 पर जाते हैं।
6. `stable_version = "1"` से वापस जाएँ और समय मापें। सेटिंग में Nova Micro हो तब भी वर्ज़न 1 में Nova Lite है। सुधार से नया वर्ज़न बनता है, लेकिन alias Blue पर रहता है।
7. CLI से alias बदलकर वास्तविक संसाधन और कोड का अंतर देखें। तय करें कि किसे आधार बनाएँगे और अंतर सुलझाकर दर्ज करें।

```bash
aws lambda update-alias --function-name "${FN}" --name live --function-version 2
terraform plan
```

#### 2-2 — एजेंट को काम दें और ख़ुद मंज़ूरी दें

Copilot, Gemini CLI या Claude Code से मैन्युअल मंज़ूरी के साथ दोहराएँ। लागू करने से पहले, कैनरी के बाद और स्विच या रोलबैक से पहले रुकवाएँ। खाता बिना ID, प्लान की गिनती और प्रतिस्थापन देखें। फिर अनुरोध, त्रुटि, समय और सुझाव जाँचें। अंत में प्लान और वास्तविक रूटिंग देखें। 2-1 से अलग Green बदलाव और मानदंड चुनें।

```text
simplechat की Lambda को live alias से Blue/Green डिप्लॉय करने में मेरी मदद करें। simplechat/terraform में काम करें और lectures/07/problem.md का 2-1 भाग अपनाएँ।

Green बदलाव: <उदाहरण: maxTokens 16 रखकर उत्तर कटने दें>
मानदंड: <उदाहरण: शून्य त्रुटि, Blue से अधिकतम दोगुना समय, stopReason से पता चले कि जवाब नहीं कटा>

Green लागू करने से पहले, कैनरी के बाद और स्विच या रोलबैक लागू करने से पहले रुककर रिपोर्ट दें। मेरी स्पष्ट मंज़ूरी की प्रतीक्षा करें। प्लान और वर्ज़न के अनुसार कॉल, त्रुटि और समय की तालिका और तर्क वाला सुझाव दें। सिर्फ़ मंज़ूर प्लान फ़ाइल लागू करें। -auto-approve, terraform destroy, स्टेट कमांड, force-unlock या AWS सेटिंग में बदलाव न करें। केवल terraform.tfvars और Green की ज़रूरी फ़ाइलें बदलें। खाता ID, ईमेल और टोकन न लिखें। कुछ अलग हो तो रुककर पूछें।
```

एजेंट आपके AWS अधिकारों से चलता है। मंज़ूरी से पहले वास्तविक कमांड और आउटपुट पढ़ें। 16 टोकन का जवाब 30–50 टोकन के उत्तर को बिना त्रुटि के काट सकता है। जवाब और `stopReason` देखें। एजेंट, निर्देश, रिपोर्ट, निर्णय, ग़लतियाँ या नियम टूटना और 2-1 से अंतर लिखें।

### होमवर्क जमा करें

[answer.md](answer.md) में स्तर, काम, नतीजे और सवाल लिखें। बताएं कि AI कहाँ इस्तेमाल किया और स्वयं क्या जाँचा। उसी `lec07` ब्रांच पर push करें।

## संदर्भ

- [Terraform वर्कफ़्लो](https://developer.hashicorp.com/terraform/intro/core-workflow) · [S3 बैकएंड](https://developer.hashicorp.com/terraform/language/backend/s3) · [AWS प्रदाता](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [AWS CLI SSO](https://docs.aws.amazon.com/cli/latest/userguide/cli-configure-sso.html) · [Bedrock दरें](https://aws.amazon.com/bedrock/pricing/) · [Secrets Manager](https://docs.aws.amazon.com/secretsmanager/latest/userguide/create_secret.html)
- [Gemini](https://ai.google.dev/gemini-api/docs/text-generation) · [Gemini की सीमाएँ](https://ai.google.dev/gemini-api/docs/rate-limits)
- [Lambda वर्ज़न](https://docs.aws.amazon.com/lambda/latest/dg/configuration-versions.html) · [भारित alias](https://docs.aws.amazon.com/lambda/latest/dg/configuring-alias-routing.html) · [Terraform alias](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lambda_alias)
- [Codespace रीबिल्ड](https://docs.github.com/en/codespaces/developing-in-a-codespace/rebuilding-the-container-in-a-codespace)
