# lambda/index.py
import json
import os
import boto3
import re  # रेगुलर एक्सप्रेशन मॉड्यूल इंपोर्ट करें।
from datetime import datetime, timedelta, timezone
from botocore.config import Config
from botocore.exceptions import ClientError


# Lambda कॉन्टेक्स्ट से रीजन निकालें।
def extract_region_from_arn(arn):
    # ARN का फ़ॉर्मैट: arn:aws:lambda:region:account-id:function:function-name
    match = re.search('arn:aws:lambda:([^:]+):', arn)
    if match:
        return match.group(1)
    return "us-east-1"  # डिफ़ॉल्ट रीजन

# हैंडलर चलने से पहले ग्लोबल क्लाइंट इनिशियलाइज़ करें।
bedrock_client = None
bedrock_region = None

# मॉडल ID
MODEL_ID = os.environ.get("MODEL_ID", "us.amazon.nova-lite-v1:0")

# ------------------------------------------------------------
# साझा Bedrock एक्सेस पर स्विच करना
# लेक्चर 07 के लिए अस्थायी व्यवस्था। फ़ाइनल प्रोजेक्ट में इसका इस्तेमाल न करें।
# होमवर्क की समय-सीमा के बाद साझा भूमिका हटा दी जाती है।
#
# अगर आपके खाते में Bedrock उपलब्ध नहीं है (सत्यापन बाकी है या दैनिक टोकन
# कोटा शून्य है), तो पाठ्यक्रम टीम के खाते में साझा भूमिका अपनाएँ
# और वहाँ Bedrock कॉल करें। सिर्फ़ Amazon Nova मॉडल उपलब्ध हैं।
# ------------------------------------------------------------
SHARED_BEDROCK_ROLE_ARN = os.environ.get("SHARED_BEDROCK_ROLE_ARN", "")
use_shared_bedrock = False   # स्विच करने के बाद यह Lambda इंस्टेंस साझा एक्सेस इस्तेमाल करता रहेगा।
shared_bedrock_client = None
shared_bedrock_expiration = None


def cannot_use_own_bedrock(error):
    # जाँचें कि क्या त्रुटि बताती है कि इस खाते में Bedrock उपलब्ध नहीं है।
    if not isinstance(error, ClientError):
        return False
    code = error.response.get("Error", {}).get("Code", "")
    message = error.response.get("Error", {}).get("Message", "")
    return ((code == "AccessDeniedException" and "being verified" in message)
            or (code == "ThrottlingException" and "tokens per day" in message))


def get_shared_bedrock_client():
    # साझा भूमिका अपनाकर उसके अस्थायी क्रेडेंशियल से Bedrock क्लाइंट बनाएँ।
    # क्रेडेंशियल एक घंटे में एक्सपायर होते हैं। पाँच मिनट से कम बचें तो उन्हें रीफ़्रेश करें।
    global shared_bedrock_client, shared_bedrock_expiration
    now = datetime.now(timezone.utc)
    if shared_bedrock_client is None or shared_bedrock_expiration - now < timedelta(minutes=5):
        sts = boto3.client('sts', region_name=bedrock_region)
        credentials = sts.assume_role(
            RoleArn=SHARED_BEDROCK_ROLE_ARN,
            RoleSessionName="simplechat-shared-bedrock"
        )["Credentials"]
        shared_bedrock_client = boto3.client(
            'bedrock-runtime',
            region_name=bedrock_region,
            aws_access_key_id=credentials["AccessKeyId"],
            aws_secret_access_key=credentials["SecretAccessKey"],
            aws_session_token=credentials["SessionToken"]
        )
        shared_bedrock_expiration = credentials["Expiration"]
    return shared_bedrock_client


def invoke_bedrock(**kwargs):
    # पहले अपने खाते में Bedrock कॉल करें। उपलब्ध न होने पर ही साझा एक्सेस लें।
    global use_shared_bedrock
    if not use_shared_bedrock:
        try:
            return bedrock_client.invoke_model(**kwargs)
        except ClientError as error:
            if not SHARED_BEDROCK_ROLE_ARN or not cannot_use_own_bedrock(error):
                raise
            print("This account cannot use Bedrock yet:", error.response["Error"]["Code"])
            print("Switching to the shared Bedrock role (temporary, for lecture 7):", SHARED_BEDROCK_ROLE_ARN)
            use_shared_bedrock = True
    return get_shared_bedrock_client().invoke_model(**kwargs)

# Bedrock की लागत सीमित रखने के लिए एक अनुरोध का आकार तय करें।
MAX_MESSAGE_CHARS = 4000     # एक मैसेज में अक्षर
MAX_HISTORY_MESSAGES = 20    # मॉडल को भेजे जाने वाले हिस्ट्री मैसेज, सबसे पुराने पहले हटाएँ

# फ़्रंटएंड के लिए HTTP रिस्पॉन्स हेडर (CORS)
RESPONSE_HEADERS = {
    "Content-Type": "application/json",
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Headers": "Content-Type,X-Amz-Date,Authorization,X-Api-Key,X-Amz-Security-Token",
    "Access-Control-Allow-Methods": "OPTIONS,POST"
}


# अमान्य अनुरोध का एक्सेप्शन (HTTP 400 लौटाता है)।
class BadRequest(Exception):
    pass


def make_response(status_code, body):
    return {
        "statusCode": status_code,
        "headers": RESPONSE_HEADERS,
        "body": json.dumps(body)
    }


# रिक्वेस्ट बॉडी की जाँच करके मैसेज और बातचीत की हिस्ट्री निकालें।
def parse_request(event):
    try:
        body = json.loads(event.get('body') or '')
    except json.JSONDecodeError:
        raise BadRequest("request body must be JSON")
    if not isinstance(body, dict):
        raise BadRequest("request body must be a JSON object")

    message = body.get('message')
    if not isinstance(message, str) or not message.strip():
        raise BadRequest("message must be a non-empty string")
    if len(message) > MAX_MESSAGE_CHARS:
        raise BadRequest(f"message must be at most {MAX_MESSAGE_CHARS} characters")

    conversation_history = body.get('conversationHistory', [])
    if not isinstance(conversation_history, list):
        raise BadRequest("conversationHistory must be a list")
    for msg in conversation_history:
        if (not isinstance(msg, dict)
                or msg.get("role") not in ("user", "assistant")
                or not isinstance(msg.get("content"), str)
                or len(msg["content"]) > MAX_MESSAGE_CHARS):
            raise BadRequest("conversationHistory has an invalid message")

    # सिर्फ़ सबसे नए MAX_HISTORY_MESSAGES मैसेज रखें।
    # बातचीत यूज़र से शुरू होनी चाहिए, इसलिए शुरुआत में असिस्टेंट के मैसेज हटा दें।
    history = conversation_history[-MAX_HISTORY_MESSAGES:]
    while history and history[0]["role"] != "user":
        history = history[1:]

    return message, history


def lambda_handler(event, context):
    try:
        # कॉन्टेक्स्ट से एक्ज़ीक्यूशन रीजन लेकर क्लाइंट इनिशियलाइज़ करें।
        global bedrock_client, bedrock_region
        if bedrock_client is None:
            bedrock_region = extract_region_from_arn(context.invoked_function_arn)
            # साझा खाते पर स्विच करने में देरी से बचने के लिए अधिक से अधिक एक बार फिर कोशिश करें।
            bedrock_client = boto3.client('bedrock-runtime', region_name=bedrock_region,
                                          config=Config(retries={"mode": "standard", "max_attempts": 2}))
            print(f"Initialized Bedrock client in region: {bedrock_region}")

        # इवेंट में Authorization हेडर के लॉगिन टोकन और ईमेल पते हो सकते हैं,
        # इसलिए पूरे इवेंट को बिना फ़िल्टर किए लॉग न करें।

        # रिक्वेस्ट बॉडी पार्स करें।
        message, conversation_history = parse_request(event)

        print("Processing message:", message)
        print("Using model:", MODEL_ID)

        # बातचीत की हिस्ट्री इस्तेमाल करें।
        messages = conversation_history.copy()

        # यूज़र का मैसेज जोड़ें।
        messages.append({
            "role": "user",
            "content": message
        })

        # Nova Lite के लिए रिक्वेस्ट पेलोड बनाएँ।
        # बातचीत की हिस्ट्री शामिल करें।
        bedrock_messages = []
        for msg in messages:
            if msg["role"] == "user":
                bedrock_messages.append({
                    "role": "user",
                    "content": [{"text": msg["content"]}]
                })
            elif msg["role"] == "assistant":
                bedrock_messages.append({
                    "role": "assistant",
                    "content": [{"text": msg["content"]}]
                })

        # invoke_model का रिक्वेस्ट पेलोड
        request_payload = {
            "messages": bedrock_messages,
            "inferenceConfig": {
                "maxTokens": 512,
                "stopSequences": [],
                "temperature": 0.7,
                "topP": 0.9
            }
        }

        # यूनिकोड को एस्केप सीक्वेंस के बिना पढ़ने योग्य रखने के लिए ensure_ascii=False इस्तेमाल करें।
        print("Calling Bedrock invoke_model API with payload:", json.dumps(request_payload, ensure_ascii=False))

        # invoke_model कॉल करें। इस खाते में Bedrock उपलब्ध न हो तो साझा Bedrock इस्तेमाल करें।
        response = invoke_bedrock(
            modelId=MODEL_ID,
            body=json.dumps(request_payload),
            contentType="application/json"
        )

        # रिस्पॉन्स पार्स करें।
        response_body = json.loads(response['body'].read())
        print("Bedrock response:", json.dumps(response_body, default=str, ensure_ascii=False))

        # रिस्पॉन्स की जाँच करें।
        if not response_body.get('output') or not response_body['output'].get('message') or not response_body['output']['message'].get('content'):
            raise Exception("No response content from the model")

        # असिस्टेंट का जवाब निकालें।
        assistant_response = response_body['output']['message']['content'][0]['text']

        # असिस्टेंट का जवाब हिस्ट्री में जोड़ें।
        messages.append({
            "role": "assistant",
            "content": assistant_response
        })

        # सफलता का रिस्पॉन्स लौटाएँ।
        return make_response(200, {
            "success": True,
            "response": assistant_response,
            "conversationHistory": messages
        })

    except BadRequest as error:
        print("Bad request:", str(error))
        return make_response(400, {
            "success": False,
            "error": str(error)
        })

    except Exception as error:
        # भूमिका ARN जैसे डीबग विवरण सिर्फ़ लॉग में रखें।
        print("Error:", str(error))
        return make_response(500, {
            "success": False,
            "error": "Internal server error"
        })
