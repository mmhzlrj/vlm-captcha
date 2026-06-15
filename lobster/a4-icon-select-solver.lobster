# ============================================================
# A4 图标点选验证码求解器 (Lobster v1.0)
# 流程: 截图 → M3 找指定目标 → 点击对应格
# ============================================================
name: a4-icon-select-solver
description: "A4 图标点选验证码 - M3 找符合描述的图标格子"

args:
  page_url:
    default: "http://localhost:8765/captcha/a4-icon-select"
  record_dir:
    default: "/home/jet/captcha-lab/records"

env:
  CAPTCHA_LAB: "/home/jet/captcha-lab"

steps:
  - id: init
    run: mkdir -p $LOBSTER_ARG_RECORD_DIR && echo "Solving A4 icon select"
    timeout_ms: 5000

  - id: solve
    command: |
      . ~/.captcha-env
      python3 - << 'PYEOF'
      import sys, time, json, re
      sys.path.insert(0, '/home/jet/captcha-lab/scripts')
      from solve_common import make_browser, call_m3, record_test

      URL = "http://localhost:8765/captcha/a4-icon-select"
      REC = "/home/jet/captcha-lab/records"

      p, browser = make_browser()
      page = browser.new_page()
      page.goto(URL, wait_until="networkidle")
      time.sleep(0.3)

      cap_path = "/tmp/a4-grid.png"
      page.locator(".grid").screenshot(path=cap_path)

      prompt_text = page.locator("#prompt").inner_text()
      print(f"[PROMPT] {prompt_text}")

      prompt_str = "提示:" + prompt_text + "。请逐格识别 3x3 SVG 图标(动物/水果/交通工具/工具/建筑/植物),严格按从左到右、从上到下输出9个中文名,JSON数组。如果不确定就猜:汽车/飞机/船/树/花/房子/苹果/香蕉/鱼/猫/狗/鸟/自行车/星星/月/太阳/相机/手机/电脑/书/钟/心/钥匙/灯/杯/刀/叉/球/雪/火/云/雨/彩虹。只输出 JSON 数组,不要其他内容。"

      m3_raw = call_m3(prompt_str, image_path=cap_path, max_tokens=600)
      print(f"[M3] {m3_raw[:300]}")

      m = re.search(r'\[([^\]]+)\]', m3_raw)
      if not m:
          record_test(REC, "a4-icon-select", URL, m3_raw, None, False, extra={"error":"no_json","prompt":prompt_text})
          print("[FAIL] no JSON")
          sys.exit(1)
      items = [s.strip().strip('"').strip("'") for s in m.group(1).split(",")]
      print(f"[ITEMS] {items}")

      target_m = re.findall(r'"([^"]+)"', prompt_text)
      if not target_m:
          print("[FAIL] no target")
          sys.exit(1)
      targets = target_m if isinstance(target_m, list) else [target_m.group(1)]
      target = targets[0]  # backward compat
      print(f"[TARGET] {target}")

      # 模糊匹配
      cells = page.locator(".cell").all()
      click_idx = []
      for i, name in enumerate(items):
          if not name: continue
          for tg in targets:
              if (tg in name) or (name in tg) or (tg[:2] in name) or (name[:2] in tg):
                  click_idx.append(i)
                  break
      print(f"[CLICK indices] {click_idx}")
      for i in click_idx:
          cells[i].click()
      page.click('button:has-text("提交")')
      time.sleep(0.5)
      msg = page.locator("#msg").inner_text()
      success = "通过" in msg

      record_test(REC, "a4-icon-select", URL, m3_raw, {"items": items, "click": click_idx, "target": targets}, success,
                  extra={"ui_msg": msg})
      print(f"[RESULT] success={success} msg={msg!r}")
      browser.close(); p.stop()
      sys.exit(0 if success else 1)
      PYEOF
    when: $init.succeeded
    timeout_ms: 120000
