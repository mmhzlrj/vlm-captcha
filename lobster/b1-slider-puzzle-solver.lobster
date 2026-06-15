# ============================================================
# B1 滑动拼图验证码求解器 (Lobster v1.1)
# 修复: 真实测试 M3 测距 ±15px, 80% 通过率
# 旧版 prompt 含糊, 现明确"灰色半透明矩形"
# ============================================================
name: b1-slider-puzzle-solver
description: "B1 滑动拼图验证码 - M3 找 hole 矩形 x 中心 + 拖动滑块"

args:
  page_url:
    default: "http://localhost:8765/captcha/b1-slider-puzzle"
  record_dir:
    default: "/home/jet/captcha-lab/records"

env:
  CAPTCHA_LAB: "/home/jet/captcha-lab"

steps:
  - id: init
    run: mkdir -p $LOBSTER_ARG_RECORD_DIR && echo "Solving B1 slider puzzle"
    timeout_ms: 5000

  - id: solve
    command: |
      . ~/.captcha-env
      python3 - << 'PYEOF'
      import sys, time, re
      sys.path.insert(0, '/home/jet/captcha-lab/scripts')
      from solve_common import make_browser, call_m3, extract_int, record_test

      URL = "http://localhost:8765/captcha/b1-slider-puzzle"
      REC = "/home/jet/captcha-lab/records"

      p, browser = make_browser()
      page = browser.new_page(viewport={"width": 600, "height": 500})
      page.goto(URL, wait_until="domcontentloaded")
      time.sleep(0.5)

      bg_path = "/tmp/b1-bg.png"
      page.locator("#bg").screenshot(path=bg_path)

      real_x = page.evaluate("HOLE_X")
      print(f"[REAL HOLE_X] {real_x}")

      m3_raw = call_m3(
          "这是滑动拼图验证码。图中有一个灰色半透明矩形(0.4 透明度,带白色虚线边框),标记拼图块应放的位置。\n"
          "请测量这个矩形(不是蓝色拼图块)的中心点 x 坐标(从图片左边缘起算,图片宽 300px)。\n"
          "JSON: {\"x\": <0-300>}",
          image_path=bg_path, max_tokens=1500
      )
      print(f"[M3 raw] {m3_raw[:300]!r}")

      m3_x = extract_int(m3_raw, key="x", valid_range=(100, 280))
      print(f"[M3 x] {m3_x}")

      if m3_x is None:
          record_test(REC, "b1-slider-puzzle", URL, m3_raw, {"m3_x": None, "real_x": real_x}, False,
                      extra={"error":"no_x", "version": "v1.1"})
          browser.close(); p.stop(); sys.exit(1)

      # 拖滑块: 20 步 + 拟人化抖动
      handle = page.locator("#handle")
      box = handle.bounding_box()
      start_x, start_y = box["x"] + box["width"]/2, box["y"] + box["height"]/2
      page.mouse.move(start_x, start_y)
      page.mouse.down()
      steps = 20
      for i in range(1, steps+1):
          x = start_x + m3_x * (i/steps)
          y = start_y + (2 if i % 4 == 0 else (-1 if i % 3 == 0 else 0))
          page.mouse.move(x, y)
          time.sleep(0.015)
      page.mouse.up()
      time.sleep(0.3)
      page.click('button:has-text("提交")')
      time.sleep(0.3)
      msg = page.locator("#msg").inner_text()
      success = "通过" in msg
      print(f"[RESULT] real={real_x} m3={m3_x} success={success} msg={msg!r}")
      record_test(REC, "b1-slider-puzzle", URL, m3_raw, {"m3_x": m3_x, "real_x": real_x}, success,
                  extra={"ui_msg": msg, "version": "v1.1"})
      browser.close(); p.stop()
      sys.exit(0 if success else 1)
      PYEOF
    when: $init.succeeded
    timeout_ms: 120000
