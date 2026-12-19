"""Generate one bilingual in-character line for a desktop-pet event.

The PowerShell host builds the persona + situation messages and passes them here.
This helper only talks to the configured OpenAI-compatible chat endpoint, makes
sure both languages are present when the pet is in foreign-language mode, and
returns JSON.  It deliberately does NOT synthesize or cache audio: TTS happens
in the desktop process at the moment the line is actually spoken.

Input JSON (path supplied with --input):
  apiUrl, apiKey, model, temperature, timeoutSeconds, extraHeaders, extraBody,
  messages, languageMode ("foreign"|"zh"), translateToZh, translateToEn,
  resultPath

Output JSON at resultPath: {"ok": true, "zh": "...", "en": "..."} or
{"ok": false, "error": "..."}.
"""
import argparse
import json
import re
import sys
import urllib.error
import urllib.request

HAN_RE = re.compile(r"[\u4e00-\u9fff]")
KANA_RE = re.compile(r"[\u3040-\u30ff]")
ACTION_RE = re.compile(
    r"\[\[\s*action\s*[:：][^\]]*\]\]|^\s*(?:action|动作)\s*[:：].*$",
    re.IGNORECASE | re.MULTILINE,
)


def extract_content(result):
    choices = result.get("choices") or []
    if choices:
        message = choices[0].get("message") or {}
        content = message.get("content") or ""
        if isinstance(content, list):
            content = "".join(
                item.get("text", "") if isinstance(item, dict) else str(item)
                for item in content
            )
        return str(content or "")
    return str(result.get("output_text") or "")


def chat(cfg, messages, timeout):
    body = {
        "messages": messages,
        "temperature": float(cfg.get("temperature", 0.8)),
    }
    model = str(cfg.get("model") or "").strip()
    if model:
        body["model"] = model
    extra_body = cfg.get("extraBody") or {}
    if isinstance(extra_body, dict):
        body.update(extra_body)
    headers = {
        "Content-Type": "application/json; charset=utf-8",
        "User-Agent": "DesktopPet/204",
    }
    api_key = str(cfg.get("apiKey") or "").strip()
    if api_key:
        headers["Authorization"] = "Bearer " + api_key
    extra_headers = cfg.get("extraHeaders") or {}
    if isinstance(extra_headers, dict):
        for key, value in extra_headers.items():
            headers[str(key)] = str(value)
    request = urllib.request.Request(
        str(cfg["apiUrl"]),
        data=json.dumps(body, ensure_ascii=False).encode("utf-8"),
        headers=headers,
        method="POST",
    )
    try:
        with urllib.request.urlopen(request, timeout=float(timeout)) as response:
            raw = response.read().decode("utf-8", errors="replace")
    except urllib.error.HTTPError as error:
        detail = error.read().decode("utf-8", errors="replace")
        raise RuntimeError("HTTP %s: %s" % (error.code, detail[:800])) from error
    except Exception as error:
        raise RuntimeError(str(error)) from error
    try:
        result = json.loads(raw)
    except Exception as error:
        raise RuntimeError("AI 返回的不是 JSON：" + raw[:300]) from error
    content = extract_content(result).strip()
    if not content:
        raise RuntimeError("AI 返回了空内容。")
    return content


def clean_fences(text):
    clean = (text or "").strip()
    clean = re.sub(r"^```(?:json)?\s*", "", clean, flags=re.I)
    clean = re.sub(r"\s*```$", "", clean)
    return clean.strip()


def parse_bilingual(reply):
    """Parse JSON, parenthesised translation, labelled lines, or two-line output."""
    raw = clean_fences(reply)
    raw = ACTION_RE.sub("", raw).strip()
    if not raw:
        return "", ""

    # 1) JSON object (some providers honour a JSON request)
    candidate = raw
    if not candidate.startswith("{"):
        m = re.search(r"\{.*\}", candidate, re.S)
        if m:
            candidate = m.group(0)
    if candidate.startswith("{"):
        try:
            obj = json.loads(candidate)
            if isinstance(obj, dict) and ("zh" in obj or "en" in obj):
                return str(obj.get("zh") or "").strip(), str(obj.get("en") or "").strip()
        except Exception:
            pass

    # 2) Parenthesised Chinese translation after the spoken line(s):
    #    こんばんは。\n（晚上好。）
    parens = [m for m in re.finditer(r"[（(]([^（()）]{1,400})[）)]", raw) if HAN_RE.search(m.group(1))]
    if parens:
        zh = " ".join(m.group(1).strip() for m in parens if m.group(1).strip()).strip()
        spoken = raw
        for m in parens:
            spoken = spoken.replace(m.group(0), " ")
        spoken = " ".join(line.strip() for line in spoken.splitlines() if line.strip()).strip()
        if spoken:
            return zh, spoken

    # 3) Labelled lines: 中文：... / English：...
    m = re.search(r"(?is)中文\s*[:：]\s*(.*?)(?:\r?\n|$).*?(?:English|外语|原文)\s*[:：]\s*(.*)", raw)
    if m:
        return m.group(1).strip(), m.group(2).strip()

    # 4) Two or more plain lines, last line is Chinese (no kana), earlier lines are spoken.
    lines = [line.strip() for line in raw.splitlines() if line.strip()]
    if len(lines) >= 2:
        last = lines[-1].strip("（）() ")
        earlier = " ".join(lines[:-1]).strip()
        if HAN_RE.search(last) and not KANA_RE.search(last) and earlier and not HAN_RE.search(earlier):
            return last, earlier

    # 5) Unknown shape: keep it as Chinese so the host can translate it to the
    #    foreign language. If it looks purely foreign, keep it as the spoken line.
    if HAN_RE.search(raw):
        return raw, ""
    return "", raw


def translate(cfg, text, prompt, timeout, label):
    prompt = str(prompt or "").strip()
    if not prompt:
        raise RuntimeError("缺少" + label + "翻译提示词。")
    reply = chat(
        cfg,
        [
            {"role": "system", "content": prompt},
            {"role": "user", "content": text},
        ],
        timeout,
    )
    result = clean_fences(reply)
    result = ACTION_RE.sub("", result).strip().strip('"').strip()
    return result


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", required=True)
    args = parser.parse_args()
    with open(args.input, "r", encoding="utf-8-sig") as file:
        cfg = json.load(file)

    result_path = str(cfg["resultPath"])
    result = {"ok": False, "zh": "", "en": "", "error": ""}
    try:
        api_url = str(cfg.get("apiUrl") or "").strip()
        if not api_url:
            raise RuntimeError("尚未配置 API 地址。")
        timeout = max(8.0, min(float(cfg.get("timeoutSeconds") or 20), 25.0))
        mode = str(cfg.get("languageMode") or "foreign").strip().lower()
        messages = cfg.get("messages") or []
        if not isinstance(messages, list) or not messages:
            raise RuntimeError("缺少情境提示词。")
        raw = chat(cfg, messages, timeout)
        zh, en = parse_bilingual(raw)
        if mode == "zh":
            zh = zh or en
            en = ""
        else:
            if not en and zh:
                try:
                    en = translate(cfg, zh, cfg.get("translateToEn"), timeout, "外语")
                except Exception:
                    en = ""
            if not zh and en:
                try:
                    zh = translate(cfg, en, cfg.get("translateToZh"), timeout, "中文")
                except Exception:
                    zh = ""
        if not zh and not en:
            raise RuntimeError("AI 没有返回可用的台词。")
        result = {"ok": True, "zh": zh, "en": en, "error": ""}
    except Exception as error:
        result = {"ok": False, "zh": "", "en": "", "error": str(error)}
    try:
        with open(result_path, "w", encoding="utf-8") as file:
            json.dump(result, file, ensure_ascii=False)
    except Exception:
        pass
    if not result["ok"]:
        print(json.dumps({"ok": False, "error": result["error"]}, ensure_ascii=True))
        return 1
    print(json.dumps({"ok": True}, ensure_ascii=True))
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as error:
        print(json.dumps({"ok": False, "error": str(error)}, ensure_ascii=True))
        sys.exit(1)
