#!/usr/bin/env python3
"""通用 Playwright 验证码求解器骨架 - 8 类型可共用。
v1.1 修复:
- record_test 接收 record 字段(避免 m3_deg=None)
- extract_first_json 增加 think 块剥离
- call_m3 增加 30倍数容错
"""
import argparse
import base64
import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path
from playwright.sync_api import sync_playwright

def make_browser():
    p = sync_playwright().start()
    browser = p.chromium.launch(headless=True, args=["--no-sandbox", "--disable-dev-shm-usage"])
    return p, browser

def shot(page, path, full=True):
    page.screenshot(path=path, full_page=full)
    return path

def shot_element(page, sel, path):
    el = page.locator(sel).first
    el.screenshot(path=path)
    return path

def find_frame(page, url_substr):
    for f in page.frames:
        if url_substr in (f.url or ""):
            return f
    return None

def call_m3(prompt, image_path=None, image_b64=None, max_tokens=2000):
    """调用 minimax_vision.py 脚本，返回纯文本"""
    cmd = ["python3", "/home/jet/captcha-lab/scripts/minimax_vision.py",
           "--prompt", prompt, "--max-tokens", str(max_tokens)]
    if image_path:
        cmd += ["--image", image_path]
    if image_b64:
        cmd += ["--image-b64", image_b64]
    r = subprocess.run(cmd, capture_output=True, text=True, timeout=180)
    if r.returncode != 0:
        raise RuntimeError(f"M3 call failed: {r.stderr}")
    return r.stdout.strip()

def strip_think(text):
    """剥离 <think>...</think> 思考块, 包括 think 截断未闭合的情况"""
    text = re.sub(r'<think>.*?</think>', '', text, flags=re.S)
    # 处理截断的 think 块
    if '<think>' in text and '</think>' not in text:
        text = text.split('<think>')[0]
    return text.strip()

def extract_first_json(text):
    """从 M3 返回中提取第一个 JSON 块（markdown ```json ... ``` 或裸 JSON）"""
    text = strip_think(text)
    # 1. markdown 代码块
    m = re.search(r"```(?:json)?\s*(\{.*?\}|\[.*?\])\s*```", text, re.S)
    if m:
        try: return json.loads(m.group(1))
        except: pass
    # 2. 裸 JSON
    m = re.search(r"(\{.*?\}|\[.*?\])", text, re.S)
    if m:
        try: return json.loads(m.group(1))
        except: pass
    return None

def extract_int(text, key=None, valid_range=(-1000, 1000), multiple_of=None):
    """从 M3 文本中提取整数. 优先 JSON key, 兜底文中数字"""
    text = strip_think(text)
    if key:
        m = re.search(r'"' + re.escape(key) + r'"\s*:\s*(-?\d+)', text)
        if m:
            n = int(m.group(1))
            if valid_range[0] <= n <= valid_range[1]:
                if multiple_of is None or n % multiple_of == 0:
                    return n
    # 兜底: 找最后一个 -?\d+
    for cand in re.findall(r'(-?\d+)', text):
        n = int(cand)
        if valid_range[0] <= n <= valid_range[1]:
            if multiple_of is None or n % multiple_of == 0:
                return n
    return None

def record_test(test_dir, captcha_type, page_url, m3_raw, parsed, success, extra=None):
    """统一记录测试结果到 records/"""
    test_dir = Path(test_dir)
    test_dir.mkdir(parents=True, exist_ok=True)
    rec = {
        "timestamp": time.strftime("%Y-%m-%dT%H:%M:%S"),
        "type": captcha_type,
        "url": page_url,
        "m3_raw": m3_raw,
        "parsed": parsed,
        "success": success,
    }
    if extra: rec.update(extra)
    fname = test_dir / f"{captcha_type}-{int(time.time()*1000)}.json"
    with open(fname, "w") as f:
        json.dump(rec, f, ensure_ascii=False, indent=2)
    return fname

if __name__ == "__main__":
    print("This is a helper module, import its functions.", file=sys.stderr)
