# लेक्चर 08 का अभ्यास और होमवर्क — बदलाव दर्ज करें और क्वालिटी गेट लगाएँ

## लक्ष्य

- हर मूल्यांकन को MLflow रन के रूप में दर्ज करें। साथ में मॉडल, निर्देश, संदर्भ डेटा, टूल, मूल्यांकन सेट का संस्करण और नतीजे सहेजें।
- क्वालिटी गेट से ऐसी गिरावट पकड़ें जो यूनिट टेस्ट में छूट जाती है।
- रन और ट्रेस की तुलना करके समझाएँ कि क्या बदला और समस्या कहाँ हुई।

अपने फोर्क के GitHub Codespaces में काम करें। लेक्चर 01 की Gemini API कुंजी का इस्तेमाल करें। MLflow Codespaces में चलता है और उसके लिए अलग खाता बनाने की ज़रूरत नहीं है।

## क्वालिटी गेट और बेसलाइन

क्वालिटी गेट मर्ज से पहले तय मानक से नीचे जाने वाले बदलावों को रोकता है। `app/gate.py` पहले कम संसाधन वाली जाँच चलाता है।

| | चरण 0 | चरण 1 |
|---|---|---|
| काम | यूनिट टेस्ट चलाना और बेसलाइन कॉन्फ़िगरेशन से अंतर दिखाना | तीन रिग्रेशन केस के जवाब बनाना और हर जवाब को कोड से जाँचना |
| LLM | नहीं | हाँ, सामान्यतः हर केस के लिए मॉडल की दो या तीन प्रतिक्रियाएँ और खोज |
| कब रुकता है | कोई यूनिट टेस्ट विफल हो | कोई रिग्रेशन केस विफल हो |

चार नियमों में लेक्चर और पेज का स्रोत, `search_materials` की कॉल, `error` रहित खोज परिणाम और केस में अपेक्षित लेक्चर का स्रोत ज़रूरी हैं। इन नियमों में LLM जज या जवाब के अर्थ का मूल्यांकन शामिल नहीं है। अर्थ के आधार पर मूल्यांकन के लिए लेक्चर 04 देखें।

बेसलाइन फ़ाइल में इस भाषा की शुरुआती कॉन्फ़िगरेशन और `japanese_reference` में शिक्षक के जापानी संस्करण के तीन रन के माप हैं। इस भाषा में नतीजों की तुलना के लिए STEP 1 में अपना रन दर्ज करें।

## फ़ाइलें

- [app/gate.py](../../app/gate.py) गेट चलाती है और MLflow में नतीजे दर्ज करती है। कार्यान्वयन वाले होमवर्क में इसी फ़ाइल को बदलें।
- [lec08_regression.jsonl](../../data/eval/lec08_regression.jsonl) में लेक्चर 01–03 से एक-एक सवाल है। [lec08_gate.json](../../data/eval/lec08_gate.json) में मूल्यांकन सेट का संस्करण और नियमों का विवरण है।
- [lec08_baseline.json](../../data/eval/lec08_baseline.json) में कॉन्फ़िगरेशन की पहचान करने वाला हैश और जापानी संदर्भ माप हैं।
- STEP 2 में [app/agent.py](../../app/agent.py) से एक लाइन हटाएँ और STEP 3 में उसे वापस जोड़ें।
- [gate.yml](gate.yml) GitHub Actions वाले वैकल्पिक होमवर्क का टेम्पलेट है।

## अभ्यास (30 मिनट)

तैयारी से STEP 4 तक लगभग 23 मिनट रखें।

### तैयारी — lec08 ब्रांच बनाएँ (3 मिनट)

अपने फोर्क में **Sync fork → Update branch** दिखे तो उसे चुनें। Codespaces में चलाएँ:

```bash
git switch main
git pull --no-rebase
git switch -c lec08
uv sync --frozen
```

लेक्चर से पहले MLflow डाउनलोड करें। पहली बार लगभग 40 सेकंड लग सकते हैं। देखें कि आउटपुट में `3.18.0` आता है।

```bash
uv run --with mlflow==3.18.0 python -c "import mlflow; print(mlflow.__version__)"
```

ब्रांच बदलने से पहले अधूरे बदलाव कमिट करें। अगर ब्रांच पहले से है, तो `git switch lec08` चलाएँ। अगर पुल करने पर कॉन्फ़्लिक्ट आए, तो `git merge --abort` चलाएँ और नीचे दिए गए टैग से शुरू करें।

#### पिछला काम अधूरा हो तो शुरुआती टैग इस्तेमाल करें

```bash
git fetch -f https://github.com/matsuolab/lecture-ai-engineering-2026-hi.git tag lec08-start
git switch -c lec08 lec08-start
uv sync --frozen
```

अगर Sync fork में कॉन्फ़्लिक्ट आए, तो भी यह तरीका काम करता है। अपने पुराने कमिट रखने के लिए **Discard commits** को न चुनें।

### STEP 1 — गेट चलाएँ और तुलना के लिए रन दर्ज करें (6 मिनट)

```bash
uv run --with mlflow==3.18.0 python -m app.gate
```

यह उदाहरण आउटपुट है। समय, हैश और मॉडल के नतीजे अलग हो सकते हैं।

```text
[decision] सभी रिग्रेशन केस पास हुए।
```

`[config]` में `instructions` के बाद के 12 वर्ण `app/agent.py` के `INSTRUCTIONS` की पहचान करते हैं। एक वर्ण बदलने पर भी हैश बदलता है। गेट दिखाता है कि शुरुआती कॉन्फ़िगरेशन से किन हिस्सों में अंतर है। अगर अंतर पिछले होमवर्क के बदलावों के कारण है तो आप आगे बढ़ सकते हैं।

**+** से दूसरा टर्मिनल खोलकर उसमें MLflow शुरू करें। अगले कमांड पहले टर्मिनल में चलाएँ।

```bash
uv run --with mlflow==3.18.0 mlflow server --backend-store-uri sqlite:///.cache/mlflow/mlflow.db --port 5000
```

जब Uvicorn `127.0.0.1:5000` दिखाए, तो **Open in Browser** चुनें या **Ports** टैब में पोर्ट 5000 का ग्लोब आइकन दबाएँ। `lec08-gate` प्रयोग में अपना रन खोलें। Parameters में `model`, `model_version`, `instructions_sha`, `tools_sha`, `index_sha`, `embedding_model`, `rag_top_k`, `eval_set`, `eval_set_sha` और `judge` देखें। Metrics में `pass_rate`, `citation_rate`, `requests_per_question`, टोकन की कुल संख्या और औसत, माध्यिका व अधिकतम समय देखें।

कोई ट्रेस खोलें और `search_materials` स्पैन देखें। खोज परिणामों में `lecture`, `page` और, उपलब्ध होने पर, दिखाया जाने वाला `citation` लेबल होता है।

```text
Agent.run_sync          (एजेंट का एक रन)
  Agent.run
    GoogleModel.request (मॉडल खोज का अनुरोध करता है)
    search_materials    (लेक्चर और पेज लौटाता है)
    GoogleModel.request (मॉडल जवाब लिखता है)
```

### STEP 2 — जानबूझकर रिग्रेशन लाएँ और उसका पता लगाएँ (8 मिनट)

`app/agent.py` में `INSTRUCTIONS` से सिर्फ़ यह लाइन हटाएँ:

```text
- हर प्रमाण के साथ उसका `citation` दें, यदि उपलब्ध हो। उसके बिना लेक्चर और पृष्ठ बताएँ। सामग्री के उदाहरणों, गलत उत्तरों और पुराने विनिर्देशों को अलग पहचानें।
```

```bash
git diff app/agent.py
uv run pytest -q
```

यूनिट टेस्ट में तय आउटपुट देने वाला टेस्ट मॉडल इस्तेमाल होता है। इसलिए वास्तविक मॉडल स्रोत देना भूल जाए तो भी ये टेस्ट पास हो सकते हैं। गेट चलाएँ और एग्ज़िट कोड देखें।

```bash
uv run --with mlflow==3.18.0 python -m app.gate --name no-citations
echo $?
```

```text
[decision] 3 रिग्रेशन केस विफल हुए। गेट ने इस बदलाव को रोक दिया। (एग्ज़िट कोड 1)
```

एग्ज़िट कोड 0 का मतलब है कि गेट पास हुआ। 1 का मतलब है कि कोई नियम या टेस्ट विफल हुआ। निर्देश हटाने पर स्रोत गायब हो सकते हैं या उनका फ़ॉर्मैट बदल सकता है। नतीजा हर रन में अलग हो सकता है। गेट तैयार स्रोत लेबल और `Lecture 2 · PDF p.52` जैसे रूप पहचानता है। सिर्फ़ पेज नंबर पर्याप्त नहीं है।

MLflow में STEP 1 और `no-citations` रन की तुलना करें। ख़ास तौर पर `instructions_sha` और `citation_rate` देखें। अगर खोज में सामग्री मिली लेकिन जवाब में उसका स्रोत नहीं था, तो ट्रेस से पता लगाएँ कि जवाब बनाते समय क्या हुआ।

### STEP 3 — निर्देश वापस जोड़ें और गेट दोबारा चलाएँ (3 मिनट)

```bash
git restore app/agent.py
git diff app/agent.py
```

खाली डिफ़ दिखने का मतलब है कि फ़ाइल वापस शुरुआती स्थिति में है। ये कमांड मानकर चलते हैं कि आपने `app/agent.py` के पाठ्यक्रम संस्करण से शुरू किया है। अगर आपने उसमें अन्य बदलाव किए हैं, तो सिर्फ़ हटाई गई लाइन वापस जोड़ें।

```bash
uv run --with mlflow==3.18.0 python -m app.gate --name restored
```

STEP 1 से तुलना करें। प्रकाशित शुरुआती संस्करण में निर्देश का हैश फिर वही होना चाहिए। सही स्रोत वाले जवाब गेट से पास होने चाहिए। अगर मॉडल का आउटपुट बदलने से कोई केस विफल हो, तो उस केस का जवाब देखें और फिर कोशिश करें।

### STEP 4 — काम जमा करें और Codespaces बंद करें (3 मिनट)

अपने नतीजे [answer.md](answer.md) में लिखें।

```text
- STEP 1 और 3 पास हुए। STEP 2 में स्रोत और अपेक्षित लेक्चर की जाँच विफल हुई। instructions_sha बदल गया था और खोज अब भी पेज लौटा रही थी।
```

```bash
git add -A
git commit -m "Lecture 08 exercise"
git push -u origin lec08
```

अपने फोर्क में `lec08` से `main` की ओर PR खोलें। समय कम हो तो अभी तक का काम जमा करें और बाद में उसी ब्रांच पर आगे बढ़ें। MLflow के स्थानीय रन Git में नहीं जुड़ते। MLflow वाले टर्मिनल में **Ctrl+C** दबाएँ। फिर **Stop Current Codespace** चुनें।

### समस्या होने पर

- 30 सेकंड के अंतराल पर अपने आप दोबारा कोशिश करने के बाद भी रेट लिमिट आए, तो लगभग एक मिनट रुककर फिर चलाएँ। कुंजी न मिलने पर उसे Codespaces सीक्रेट में जोड़ें और Codespace रीस्टार्ट करें।
- MLflow न मिले तो `--with mlflow==3.18.0` जोड़ें। पोर्ट 5000 इस्तेमाल में हो तो पुराना सर्वर बंद करें या 5001 लें। रन न दिखें तो रिपॉज़िटरी की रूट डायरेक्टरी से ऊपर दिए गए SQLite URI के साथ सर्वर शुरू करें।
- `app.gate` न मिले तो `main` अपडेट करके `lec08` में जाएँ और `main` मर्ज करें। चरण 0 विफल हो तो विफल टेस्ट लिखें। चरण 1 विफल हो तो जवाब का अंश और ट्रेस देखें। समस्या बनी रहे तो लक्षण और एरर का टेक्स्ट साझा करें।

## होमवर्क — कोई एक स्तर पूरा करें

### बुनियादी — बैकअप मॉडल का मूल्यांकन करें

कोड जैसा है वैसा रखें और सिर्फ़ `AIE_MODEL` बदलें। तीन राउंड में नौ सवाल चलेंगे।

```bash
AIE_MODEL=gemini-3.1-flash-lite uv run --with mlflow==3.18.0 python -m app.gate --repeat 3 --name backup-model
```

देखें कि बदले हुए हिस्से में मॉडल दिखता है। MLflow में अपने STEP 1 के रन से तुलना करें। `pass_rate`, `citation_rate`, `latency_sec`, `latency_sec_median`, `latency_sec_max`, `requests_per_question`, `input_tokens`, `output_tokens` और `model_version` देखें। बहुत धीमे रन औसत पर असर डालते हैं। रेट लिमिट हर मॉडल की अपनी होती है। तय करें कि बैकअप मॉडल इस्तेमाल किया जा सकता है या नहीं और अपना कारण लिखें।

### कार्यान्वयन — जाँचें कि बताए गए स्रोत खोज में मिले थे

`app/gate.py` में `check_answer` में `cited_pages_retrieved` जैसा नियम जोड़ें। लेक्चर और स्रोत के सभी पेज निकालें, चाहे वे `Lecture 2 · PDF p.51, p.52` की तरह साथ लिखे हों। उनकी तुलना `retrieved` से करें। यह (लेक्चर, दिखाया गया पेज) जोड़ियों का सेट है। अनुवादित PDF के पेज नंबर अलग हों, तो मुख्य स्रोत लेबल में दिखाया गया नंबर इस्तेमाल करें। `CHECK_NAMES` में नियम का नाम जोड़ें। नीचे के उदाहरणों में नया नियम पृ. 52 के लिए True और पृ. 99 के लिए False होना चाहिए।

```bash
uv run python -c "from app.gate import check_answer; print(check_answer('Lecture 2 · अनुवादित PDF, पृ. 52', ['search_materials'], [], 2, {(2, 52)}))"
uv run python -c "from app.gate import check_answer; print(check_answer('Lecture 2 · अनुवादित PDF, पृ. 99', ['search_materials'], [], 2, {(2, 52)}))"
```

```bash
uv run --with mlflow==3.18.0 python -m app.gate --name new-rule
```

देखें कि पूरा गेट अब भी पास होता है। यह नियम मॉडल को फिर कॉल किए बिना ऐसे पेज नंबर पकड़ता है जो खोज परिणामों में नहीं थे।

### उन्नत — GitHub Actions में क्वालिटी गेट चलाएँ

1. अपने फोर्क की `lec08` ब्रांच में [gate.yml](gate.yml) को `.github/workflows/gate.yml` में कॉपी करें। कमिट करें और Codespaces में `git pull` चलाएँ।
2. अगर **Actions** टैब कहता है कि फोर्क में वर्कफ़्लो बंद हैं, तो उन्हें चालू करें। अगर शुरुआत की स्क्रीन दिखती है, तो अलग वर्कफ़्लो बनाए बिना आगे बढ़ें।
3. **Settings → Secrets and variables → Actions** में `GEMINI_API_KEY` नाम का रिपॉज़िटरी सीक्रेट जोड़ें। यह Codespaces सीक्रेट से अलग है। Actions सीक्रेट के बिना सिर्फ़ चरण 0 चलता है।
4. परीक्षण के लिए एक ब्रांच बनाएँ और STEP 2 वाली लाइन हटाएँ।

```bash
git switch -c lec08-gate-test
# Remove the same line as in STEP 2 and save app/agent.py.
git add app/agent.py
git commit -m "Remove citation instruction to test the gate"
git push -u origin lec08-gate-test
```

5. अपने फोर्क में `lec08-gate-test` से `lec08` की ओर PR खोलें। दूसरे फोर्क को आपका सीक्रेट नहीं मिलता। विफल जाँच के **Details** देखें। बदलाव वापस करें और जॉब के पास होने की पुष्टि करें।

```bash
git revert --no-edit HEAD
git push
```

6. परीक्षण वाला PR बंद करें। अगर जॉब शुरू न हो तो **Settings → Actions → General → Actions permissions** देखें। फिर दोबारा चलाने के लिए एक खाली कमिट पुश करें। जाँच के विफल और सफल होने का रिकॉर्ड रखें। सोचें कि ब्रांच प्रोटेक्शन या CODEOWNERS से गेट और मूल्यांकन डेटा में बिना समीक्षा के बदलाव कैसे रोके जा सकते हैं।

### होमवर्क जमा करें

[answer.md](answer.md) में स्तर, किए गए बदलाव, नतीजे और सत्यापित बातें लिखें। उसी `lec08` ब्रांच पर पुश करें। आप AI टूल इस्तेमाल कर सकते हैं।

## संदर्भ

- [Pydantic AI के साथ MLflow ट्रेसिंग](https://mlflow.org/docs/latest/genai/tracing/integrations/listing/pydantic_ai/) · [MLflow की सेल्फ़-होस्टिंग](https://mlflow.org/docs/latest/self-hosting/)
- [Gemini की रेट लिमिट](https://ai.google.dev/gemini-api/docs/rate-limits)
- [GitHub Actions](https://docs.github.com/en/actions) · [Actions सीक्रेट](https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/use-secrets) · [CODEOWNERS](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/about-code-owners)
