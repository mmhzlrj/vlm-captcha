# ============================================================
# B5 语义推理网格验证码求解器 (Lobster v1.1)
# 修复: 让 M3 直接输出格子编号(0-8)而不是9个图标名
# 旧版让 M3 输出9个名字再关键词匹配,导致 0% (P0 bug)
# ============================================================
name: b5-semantic-grid-solver
description: "B5 语义推理网格 (3x3) 验证码 - M3 直接输出格子编号"

args:
  page_url:
    default: "http://localhost:8765/captcha/b5-semantic-grid"
  record_dir:
    default: "/home/jet/captcha-lab/records"

env:
  CAPTCHA_LAB: "/home/jet/captcha-lab"

steps:
  - id: init
    run: mkdir -p $LOBSTER_ARG_RECORD_DIR && echo "Solving B5 semantic grid"
    timeout_ms: 5000

  - id: solve
    command: |
      . ~/.captcha-env
      python3 - << 'PYEOF'
      import sys, time, re, json
      sys.path.insert(0, '/home/jet/captcha-lab/scripts')
      from solve_common import make_browser, call_m3, record_test

      URL = "http://localhost:8765/captcha/b5-semantic-grid"
      REC = "/home/jet/captcha-lab/records"

      p, browser = make_browser()
      page = browser.new_page(viewport={"width": 500, "height": 500})
      page.goto(URL, wait_until="networkidle")
      time.sleep(0.3)

      cap_path = "/tmp/b5-grid.png"
      page.locator(".grid").screenshot(path=cap_path)

      prompt = page.locator("#prompt").inner_text()
      print(f"[PROMPT] {prompt}")

      # P1 修复: 让 M3 直接输出格子编号数组(0-8),从左到右从上到下
      # 不再让 M3 输出9个名字再关键词匹配
      m3_raw = call_m3(
          f"任务: {prompt}\n"
          f"图中是一个 3x3 网格(共 9 格)。请逐格识别每个图标的含义,直接判断哪些格子符合要求。\n"
          f"格子编号规则: 从左到右、从上到下编号 0-8(第1行0/1/2,第2行3/4/5,第3行6/7/8)。\n"
          f"只输出符合要求的格子编号数组(从小到大),例如 [0, 3, 5]。\n"
          f"只输出 JSON 数组,不要任何其他内容。",
          image_path=cap_path, max_tokens=200
      )
      print(f"[M3] {m3_raw!r}")

      m3_stripped = re.sub(r'<think>.*?</think>', '', m3_raw, flags=re.S)
      m = re.search(r'\[\s*(\d+\s*(?:,\s*\d+\s*)*)\]', m3_stripped)
      if not m:
          record_test(REC, "b5-semantic-grid", URL, m3_raw, None, False, extra={"error":"no_array","prompt":prompt})
          sys.exit(1)
      click_idx = sorted({int(x.strip()) for x in m.group(1).split(",") if x.strip()})
      click_idx = [i for i in click_idx if 0 <= i <= 8]
      print(f"[CLICK idx] {click_idx}")

      cells = page.locator(".cell").all()
      for i in click_idx:
          cells[i].click()
      page.click('button:has-text("提交")')
      time.sleep(0.3)
      msg = page.locator("#msg").inner_text()
      success = "通过" in msg

      record_test(REC, "b5-semantic-grid", URL, m3_raw, {"click": click_idx, "prompt": prompt}, success,
                  extra={"ui_msg": msg})
      print(f"[RESULT] success={success} msg={msg!r}")
      browser.close(); p.stop()
      sys.exit(0 if success else 1)
      PYEOF
    when: $init.succeeded
    timeout_ms: 120000
