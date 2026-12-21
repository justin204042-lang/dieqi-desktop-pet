import argparse
import json
import sys
import urllib.error
import urllib.request


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--input")
    args = parser.parse_args()
    if args.input:
        with open(args.input, "r", encoding="utf-8-sig") as file:
            request_data = json.load(file)
    else:
        request_data = json.loads(sys.stdin.buffer.read().decode("utf-8-sig"))
    body = {
        "messages": request_data.get("messages", []),
        "temperature": request_data.get("temperature", 0.8),
    }
    model = str(request_data.get("model") or "").strip()
    if model:
        body["model"] = model
    extra_body = request_data.get("extraBody") or {}
    if isinstance(extra_body, dict):
        # 配置里的 extraBody 只用于思考开关等普通参数；工具只能由调用方顶层显式传入，
        # 防止后台/非搜索请求意外携带 tools 或 tool_choice。
        extra_body = {
            key: value
            for key, value in extra_body.items()
            if key not in ("tools", "tool_choice")
        }
        body.update(extra_body)
    # DeepSeek 官方联网搜索：服务端工具，客户端不需要执行任何工具；
    # 是否搜索由模型决定，因此不传 tool_choice（官方也不允许强制指定）。
    tools = request_data.get("tools") or []
    if isinstance(tools, list) and tools:
        body["tools"] = tools

    headers = {
        "Content-Type": "application/json; charset=utf-8",
        "User-Agent": "DesktopPet/14",
    }
    api_key = str(request_data.get("apiKey") or "").strip()
    if api_key:
        headers["Authorization"] = f"Bearer {api_key}"
    headers.update(request_data.get("extraHeaders") or {})

    payload = json.dumps(body, ensure_ascii=False).encode("utf-8")
    request = urllib.request.Request(
        str(request_data["apiUrl"]),
        data=payload,
        headers=headers,
        method="POST",
    )
    try:
        with urllib.request.urlopen(
            request,
            timeout=float(request_data.get("timeoutSeconds", 30)),
        ) as response:
            result = json.loads(response.read().decode("utf-8"))
    except urllib.error.HTTPError as error:
        detail = error.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"HTTP {error.code}: {detail}") from error
    except Exception as error:
        raise RuntimeError(str(error)) from error

    if isinstance(result, dict) and result.get("error"):
        error_data = result.get("error") or {}
        if isinstance(error_data, dict):
            message = error_data.get("message") or json.dumps(error_data, ensure_ascii=False)
        else:
            message = str(error_data)
        raise RuntimeError(f"AI 服务返回错误：{message}")

    content = ""
    message = {}
    finish_reason = ""
    choices = result.get("choices") or []
    if choices:
        choice = choices[0] or {}
        finish_reason = str(choice.get("finish_reason") or "")
        message = choice.get("message") or {}
        content = message.get("content") or ""
        if isinstance(content, list):
            content = "".join(
                item.get("text", "") if isinstance(item, dict) else str(item)
                for item in content
            )
    elif result.get("output_text"):
        content = result["output_text"]

    if content is None:
        content = ""

    # 来源只用于聊天窗口展示：从 message.annotations 的 url_citation 里取，按 URL 去重。
    # 不把来源拼进 content，因此不会被气泡/语音朗读，也不会写进聊天历史。
    sources = []
    seen_urls = set()
    for annotation in message.get("annotations") or []:
        if not isinstance(annotation, dict) or annotation.get("type") != "url_citation":
            continue
        citation = annotation.get("url_citation") or {}
        if not isinstance(citation, dict):
            continue
        url = str(citation.get("url") or "").strip()
        if not url or url in seen_urls:
            continue
        title = str(citation.get("title") or "").strip() or url
        seen_urls.add(url)
        sources.append({"title": title, "url": url})
        if len(sources) >= 5:
            break

    # 有时模型完成了搜索却没有在 message.annotations 里附引用角标；此时回退到
    # server_tool_calls 的搜索结果，仍然把来源展示在聊天窗口（同样不进入台词/历史）。
    if not sources:
        for step in message.get("server_tool_calls") or []:
            if not isinstance(step, dict):
                continue
            for call in step.get("calls") or []:
                if not isinstance(call, dict):
                    continue
                if call.get("type") != "deepseek_web_search":
                    continue
                for item in call.get("sources") or []:
                    if not isinstance(item, dict):
                        continue
                    url = str(item.get("url") or "").strip()
                    if not url or url in seen_urls:
                        continue
                    title = str(item.get("title") or "").strip() or url
                    seen_urls.add(url)
                    sources.append({"title": title, "url": url})
                    if len(sources) >= 5:
                        break
                if len(sources) >= 5:
                    break
            if len(sources) >= 5:
                break

    # 每日搜索次数：优先用官方 usage.server_tool_use 计数，缺失时回退数 server_tool_calls。
    usage = result.get("usage") or {}
    server_usage = usage.get("server_tool_use") or {}
    search_count = 0
    if isinstance(server_usage, dict):
        for key in ("tool_search", "tool_image_search", "web_search_requests"):
            try:
                search_count += int(server_usage.get(key) or 0)
            except (TypeError, ValueError):
                pass
    if search_count == 0:
        for step in message.get("server_tool_calls") or []:
            if not isinstance(step, dict):
                continue
            for call in step.get("calls") or []:
                if not isinstance(call, dict):
                    continue
                action = call.get("action") or {}
                if (
                    call.get("type") == "deepseek_web_search"
                    and isinstance(action, dict)
                    and action.get("type") == "search"
                ):
                    search_count += 1
    if search_count == 0 and sources:
        search_count = 1

    print(
        json.dumps(
            {
                "ok": True,
                "content": str(content),
                "sources": sources,
                "searchCount": search_count,
                "finishReason": finish_reason,
            },
            ensure_ascii=True,
        )
    )


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        print(
            json.dumps({"ok": False, "error": str(error)}, ensure_ascii=True),
            file=sys.stdout,
        )
        sys.exit(1)
