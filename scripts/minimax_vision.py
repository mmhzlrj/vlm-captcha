#!/usr/bin/env python3
"""通用 MiniMax M3 视觉调用工具 - 用于验证码识别。
用法：
  echo "image_path" | python3 minimax_vision.py --prompt "请识别图中文字"
  python3 minimax_vision.py --image <path> --prompt "..."
  python3 minimax_vision.py --image-b64 <base64> --prompt "..."
  python3 minimax_vision.py --image-url <url> --prompt "..."
输出：纯文本（MiniMax M3 回复内容）
"""
import argparse
import base64
import json
import os
import sys
import urllib.request
import urllib.error

# 优先用 Coding Plan (Ultra) 国内 baseUrl
API_KEY = os.environ.get("MINIMAX_CODE_PLAN_KEY") or os.environ.get("MINIMAX_API_KEY")
if not API_KEY:
    print("ERROR: MINIMAX_CODE_PLAN_KEY env var not set", file=sys.stderr)
    sys.exit(2)

BASE_URL = "https://api.minimaxi.com/v1"
MODEL = "MiniMax-M3"

def build_image_part(image_path=None, image_b64=None, image_url=None, mime="image/jpeg"):
    if image_path:
        with open(image_path, "rb") as f:
            data = base64.b64encode(f.read()).decode()
        return {"type": "image_url", "image_url": {"url": f"data:{mime};base64,{data}"}}
    if image_b64:
        return {"type": "image_url", "image_url": {"url": f"data:{mime};base64,{image_b64}"}}
    if image_url:
        if image_url.startswith("data:"):
            return {"type": "image_url", "image_url": {"url": image_url}}
        return {"type": "image_url", "image_url": {"url": image_url}}
    return None

def call_m3(messages, model=MODEL, max_tokens=1024, temperature=0.0):
    payload = {
        "model": model,
        "messages": messages,
        "max_tokens": max_tokens,
        "temperature": temperature,
    }
    data = json.dumps(payload).encode("utf-8")
    req = urllib.request.Request(
        f"{BASE_URL}/chat/completions",
        data=data,
        headers={
            "Authorization": f"Bearer {API_KEY}",
            "Content-Type": "application/json",
        },
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=120) as resp:
        result = json.loads(resp.read().decode("utf-8"))
    return result["choices"][0]["message"]["content"]

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--prompt", required=True, help="提问文本")
    ap.add_argument("--image", help="本地图片路径")
    ap.add_argument("--image-b64", help="base64 编码图片")
    ap.add_argument("--image-url", help="图片 URL 或 data: URI")
    ap.add_argument("--mime", default="image/jpeg")
    ap.add_argument("--model", default=MODEL)
    ap.add_argument("--max-tokens", type=int, default=1024)
    ap.add_argument("--temperature", type=float, default=0.0)
    ap.add_argument("--json-out", help="把原始 API 响应写到该文件")
    args = ap.parse_args()

    img_part = build_image_part(args.image, args.image_b64, args.image_url, args.mime)
    user_content = [{"type": "text", "text": args.prompt}]
    if img_part:
        user_content.append(img_part)
    messages = [{"role": "user", "content": user_content}]
    try:
        text = call_m3(messages, args.model, args.max_tokens, args.temperature)
    except urllib.error.HTTPError as e:
        body = e.read().decode("utf-8", errors="replace")
        print(f"HTTP {e.code}: {body}", file=sys.stderr)
        sys.exit(1)
    print(text)
    if args.json_out:
        with open(args.json_out, "w") as f:
            json.dump({"prompt": args.prompt, "response": text}, f, ensure_ascii=False, indent=2)

if __name__ == "__main__":
    main()
