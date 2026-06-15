# ============================================================
# A3 算式验证码求解器 (Lobster v1.0)
# 流程: 截图 → M3 提取算式 → python eval → 提交
# ============================================================
name: a3-arithmetic-solver
description: "A3 算式验证码 - M3 读算式 + 本地计算"

args:
  page_url:
    default: "http://localhost:8765/captcha/a3-arithmetic"
  record_dir:
    default: "/home/jet/captcha-lab/records"

env:
  CAPTCHA_LAB: "/home/jet/captcha-lab"

steps:
  - id: init
    run: mkdir -p $LOBSTER_ARG_RECORD_DIR && echo "Solving A3 arithmetic"
    timeout_ms: 5000

  - id: solve
    command: |
      . ~/.captcha-env
      python3 - << 'PYEOF'
      import sys, time, re, json
      sys.path.insert(0, '/home/jet/captcha-lab/scripts')
      from solve_common import make_browser, call_m3, record_test

      URL = "http://localhost:8765/captcha/a3-arithmetic"
      REC = "/home/jet/captcha-lab/records"

      p, browser = make_browser()
      page = browser.new_page()
      page.goto(URL, wait_until="networkidle")
      time.sleep(0.3)

      expr_path = "/tmp/a3-expr.png"
      page.locator(".box").screenshot(path=expr_path)

      m3_raw = call_m3(
          "这是数学算式（如 12 + 5 = ?）。请只输出算式本身（不含 = ? 部分），用标准运算符 + - *。例：12+5",
          image_path=expr_path, max_tokens=300
      )
      print(f"[M3] {m3_raw!r}")

      # 提取算式
      expr = re.search(r'(\d+\s*[\+\-\*×]\s*\d+)', m3_raw)
      if not expr:
          print("[FAIL] no expr extracted")
          record_test(REC, "a3-arithmetic", URL, m3_raw, None, False, extra={"error":"no_expr"})
          sys.exit(1)
      expr_clean = expr.group(1).replace(" ", "").replace("×", "*")
      print(f"[EXPR] {expr_clean}")

      # 本地算
      result = eval(expr_clean)
      print(f"[CALC] {expr_clean} = {result}")

      page.fill("#ans", str(int(result)))
      page.click('button:has-text("验证")')
      time.sleep(0.5)
      msg = page.locator("#msg").inner_text()
      success = "正确" in msg or "通过" in msg

      record_test(REC, "a3-arithmetic", URL, m3_raw, {"expr": expr_clean, "result": int(result)}, success,
                  extra={"ui_msg": msg})
      print(f"[RESULT] success={success} msg={msg!r}")
      browser.close(); p.stop()
      sys.exit(0 if success else 1)
      PYEOF
    when: $init.succeeded
    timeout_ms: 120000
