"""Small OpenAI-compatible chat helper that returns one JSON object.

Used by three optional, app-driven AI jobs in Dieqi Pet:
  * memory extraction from a normal chat turn
  * structured reminder actions ("tool" planner)
  * screen-interest gate before a proactive comment

The PowerShell host builds all prompts and validates/executes every action.
This helper only transports the request, strips optional reasoning markup and
parses the first complete JSON object. It never writes user content to disk
except the caller-provided result file (which the host deletes afterwards).
"""

import argparse
import json
import re
import sys
import urllib.error
import urllib.request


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


def strip_reasoning(text):
    clean = str(text or "")
    clean = re.sub(r"<think(?:ing)?>.*?</think(?:ing)?>", "", clean, flags=re.I | re.S)
    clean = re.sub(r"^\s*```[a-zA-Z0-9_-]*\s*", "", clean)
    clean = re.sub(r"\s*```\s*$", "", clean)
    return clean.strip()


def extract_json(text):
    raw = strip_reasoning(text)
    if not raw:
        raise ValueError("AI 返回了空内容。")
    try:
        value = json.loads(raw)
        if isinstance(value, dict):
            return value
    except Exception:
        pass

    # Scan balanced objects so braces inside quoted strings are handled.
    for start in [m.start() for m in re.finditer(r"\{", raw)]:
        depth = 0
        in_string = False
        escaped = False
        for pos in range(start, len(raw)):
            ch = raw[pos]
            if in_string:
                if escaped:
                    escaped = False
                elif ch == "\\":
                    escaped = True
                elif ch == '"':
                    in_string = False
                continue
            if ch == '"':
                in_string = True
            elif ch == "{":
                depth += 1
            elif ch == "}":
                depth -= 1
                if depth == 0:
                    candidate = raw[start : pos + 1]
                    try:
                        value = json.loads(candidate)
                        if isinstance(value, dict):
                            return value
                    except Exception:
                        break
    raise ValueError("AI 返回的内容不是可解析的 JSON 对象：" + raw[:240])


def chat(cfg, messages, timeout):
    body = {
        "messages": messages,
        "temperature": float(cfg.get("temperature", 0.3)),
    }
    model = str(cfg.get("model") or "").strip()
    if model:
        body["model"] = model
    extra_body = cfg.get("extraBody") or {}
    if isinstance(extra_body, dict):
        body.update(extra_body)
    headers = {
        "Content-Type": "application/json; charset=utf-8",
        "User-Agent": "DesktopPet/220",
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
    content = extract_content(result)
    if not str(content).strip():
        raise RuntimeError("AI 返回了空内容。")
    return content


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", required=True)
    args = parser.parse_args()
    with open(args.input, "r", encoding="utf-8-sig") as file:
        cfg = json.load(file)
    result_path = str(cfg["resultPath"])
    result = {"ok": False, "data": None, "error": ""}
    try:
        api_url = str(cfg.get("apiUrl") or "").strip()
        if not api_url:
            raise RuntimeError("尚未配置 API 地址。")
        timeout = max(5.0, min(float(cfg.get("timeoutSeconds") or 25), 45.0))
        messages = cfg.get("messages") or []
        if not isinstance(messages, list) or not messages:
            raise RuntimeError("缺少提示词。")
        raw = chat(cfg, messages, timeout)
        result = {"ok": True, "data": extract_json(raw), "error": ""}
    except Exception as error:
        result = {"ok": False, "data": None, "error": str(error)}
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
