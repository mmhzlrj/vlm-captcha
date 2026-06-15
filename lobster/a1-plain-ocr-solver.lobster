# ============================================================
# A1 字符 OCR 验证码求解器 (Lobster v1.0)
# 流程: 打开页面 → 截 canvas → M3 识别 → input 输入 → 提交 → 验证
# 测试场: http://localhost:8765/captcha/a1-plain-ocr
# ============================================================
name: a1-plain-ocr-solver
description: "A1 字符 OCR (4位) 验证码求解 - MiniMax M3 视觉"

args:
  page_url:
    default: "http://localhost:8765/captcha/a1-plain-ocr"
    description: "验证码页面 URL"
  record_dir:
    default: "/home/jet/captcha-lab/records"
    description: "测试记录保存目录"

env:
  CAPTCHA_LAB: "/home/jet/captcha-lab"
  PYTHONUNBUFFERED: "1"

steps:
  - id: init
    run: |
      mkdir -p $LOBSTER_ARG_RECORD_DIR
      echo "Solving A1 plain OCR captcha at $LOBSTER_ARG_PAGE_URL"
      echo "Timestamp: $(date -Iseconds)"
    timeout_ms: 10000

  - id: capture_and_solve
    command: |
      . ~/.captcha-env
      python3 - << 'PYEOF'
      import sys, time, json
      sys.path.insert(0, '/home/jet/captcha-lab/scripts')
      from solve_common import make_browser, call_m3, extract_first_json, record_test
      from playwright.sync_api import sync_playwright

      URL = "http://localhost:8765/captcha/a1-plain-ocr"
      REC_DIR = "/home/jet/captcha-lab/records"

      p, browser = make_browser()
      page = browser.new_page()
      page.goto(URL, wait_until="networkidle")

      # 1. 截 canvas (验证码图片)
      canvas_path = "/tmp/a1-canvas.png"
      page.locator("#cap").screenshot(path=canvas_path)
      print(f"[OK] canvas screenshot: {canvas_path}")

      # 2. M3 识别
      m3_raw = call_m3(
          "这张图片里是4位字符验证码（大写字母+数字），请只输出这4个字符，不要任何其他内容。",
          image_path=canvas_path, max_tokens=50
      )
      print(f"[M3] raw: {m3_raw!r}")

      # 3. 解析：去掉 think 标签 + markdown + 取前 4 个字符（去非字母数字）
      import re
      # 去掉 <think>...</think> 思考块
      m3_stripped = re.sub(r'<think>.*?</think>', '', m3_raw, flags=re.S).strip()
      m3_stripped = m3_stripped.replace("```", "").strip()
      # 取前 4 个字母数字
      clean = re.sub(r'[^A-Za-z0-9]', '', m3_stripped)[:4].upper()
      print(f"[PARSED] {clean!r}")

      # 4. 获取页面实际答案（仅测试用）
      real_answer = page.evaluate("ANSWER")
      print(f"[REAL] page answer: {real_answer!r}")

      # 5. 填入并提交
      page.fill("#ans", clean)
      page.click('button:has-text("验证")')
      time.sleep(0.5)
      msg = page.locator("#msg").inner_text()
      success = "通过" in msg

      # 6. 记录
      rec = record_test(REC_DIR, "a1-plain-ocr", URL, m3_raw, clean, success,
                       extra={"real_answer": real_answer, "ui_msg": msg})
      print(f"[REC] {rec}")
      print(f"[RESULT] success={success} msg={msg!r}")

      browser.close(); p.stop()
      sys.exit(0 if success else 1)
      PYEOF
    when: $init.succeeded
    timeout_ms: 120000

  - id: report
    command: |
      echo "=== A1 Solver Run Complete ==="
      cat /tmp/a1-canvas.png > /dev/null 2>&1 && echo "screenshot saved"
      ls -lt $LOBSTER_ARG_RECORD_DIR | head -3
    timeout_ms: 10000
