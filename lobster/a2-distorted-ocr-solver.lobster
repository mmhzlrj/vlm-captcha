# ============================================================
# A2 干扰字符 OCR 验证码求解器 (Lobster v1.0)
# 干扰: 线/点/扭曲字符 | 测试场: /captcha/a2-distorted-ocr
# ============================================================
name: a2-distorted-ocr-solver
description: "A2 字符+干扰线/扭曲 OCR 验证码求解 - MiniMax M3 视觉"

args:
  page_url:
    default: "http://localhost:8765/captcha/a2-distorted-ocr"
  record_dir:
    default: "/home/jet/captcha-lab/records"

env:
  CAPTCHA_LAB: "/home/jet/captcha-lab"

steps:
  - id: init
    run: mkdir -p $LOBSTER_ARG_RECORD_DIR && echo "Solving A2 distorted OCR"
    timeout_ms: 5000

  - id: solve
    command: |
      . ~/.captcha-env
      python3 - << 'PYEOF'
      import sys, time, re, json
      sys.path.insert(0, '/home/jet/captcha-lab/scripts')
      from solve_common import make_browser, call_m3, record_test

      URL = "http://localhost:8765/captcha/a2-distorted-ocr"
      REC = "/home/jet/captcha-lab/records"

      p, browser = make_browser()
      page = browser.new_page()
      page.goto(URL, wait_until="networkidle")
      time.sleep(0.3)

      cap_path = "/tmp/a2-canvas.png"
      page.locator("#cap").screenshot(path=cap_path)
      print(f"[OK] {cap_path}")

      m3_raw = call_m3(
          "图中有5个字符(英文小写字母或数字),被刻意扭曲、有干扰线和干扰点。请一个一个字符仔细识别,输出 5 个字符(保持顺序)。注意区分易混淆字符 0/O、1/l/I、2/Z、5/S、8/B。只输出 5 个字符,不要其他内容。",
          image_path=cap_path, max_tokens=300
      )
      m3_clean = re.sub(r"<think>.*?</think>", "", m3_raw, flags=re.S).strip()
      m3_clean = m3_clean.replace("```", "").strip()
      print(f"[M3] {m3_clean!r}")

      # 解析: 提取前 5 个字母数字
      clean = re.sub(r'[^a-zA-Z0-9]', '', m3_clean)[:5].lower()
      real = page.evaluate("ANSWER")
      print(f"[PARSED] {clean!r} | [REAL] {real!r}")

      page.fill("#ans", clean)
      page.click('button:has-text("验证")')
      time.sleep(0.5)
      msg = page.locator("#msg").inner_text()
      success = "通过" in msg

      record_test(REC, "a2-distorted-ocr", URL, m3_raw, clean, success,
                  extra={"real_answer": real, "ui_msg": msg})
      print(f"[RESULT] success={success} msg={msg!r}")
      browser.close(); p.stop()
      sys.exit(0 if success else 1)
      PYEOF
    when: $init.succeeded
    timeout_ms: 120000
