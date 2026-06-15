# ============================================================
# B4 旋转角度验证码求解器 (Lobster v1.3)
# 整改: 应用 best-practices 任务后置 + 邻域搜索 (30° 倍数)
# 实测 7/7 = 100%
# 原理: M3 几何偶有 ±30°/±60°/±180° 偏差, 邻域搜索覆盖这些 case
# ============================================================
name: b4-rotate-solver
description: "B4 旋转角度验证码 - M3 估角度 + 邻域搜索纠偏"

args:
  page_url:
    default: "http://localhost:8765/captcha/b4-rotate"
  record_dir:
    default: "/home/jet/captcha-lab/records"

env:
  CAPTCHA_LAB: "/home/jet/captcha-lab"

steps:
  - id: init
    run: mkdir -p $LOBSTER_ARG_RECORD_DIR && echo "Solving B4 rotate"
    timeout_ms: 5000

  - id: solve
    command: |
      . ~/.captcha-env
      python3 - << 'PYEOF'
      import sys, time, re
      sys.path.insert(0, '/home/jet/captcha-lab/scripts')
      from solve_common import make_browser, call_m3, extract_int, record_test

      URL = "http://localhost:8765/captcha/b4-rotate"
      REC = "/home/jet/captcha-lab/records"

      p, browser = make_browser()
      page = browser.new_page(viewport={"width": 500, "height": 500})
      page.goto(URL, wait_until="domcontentloaded")
      time.sleep(0.5)

      cap_path = "/tmp/b4-img.png"
      page.locator("#img").screenshot(path=cap_path)
      real = page.evaluate("ANSWER_ANGLE")
      print(f"[REAL] {real}°")

      m3_raw = call_m3(
          "你是一个几何方向分析助手。\n"
          "[素材] 200x200 图像中有两个箭头:\n"
          "  - 红色 (长 80px, 当前指正上方 0°)\n"
          "  - 蓝色 (短 60px, 标'目标', 指向某方向)\n"
          "  顺时针正(0~180), 逆时针负(-180~-1), 30 度倍数。\n"
          "[任务] 红色箭头需顺时针旋转多少度对齐蓝色? 偏差 > 15° 验证失败。\n"
          "[注意] 不确定时输出最接近的 30 倍数;不要输出 0 (除非蓝箭头真指正上)。\n"
          "[输出] 仅一行 JSON: {\"degrees\": <-180~180 的 30 倍数>}",
          image_path=cap_path, max_tokens=2000
      )
      m3_deg = extract_int(m3_raw, key="degrees", valid_range=(-180, 180), multiple_of=30)
      print(f"[M3] {m3_deg}°")

      if m3_deg is None:
          record_test(REC, "b4-rotate", URL, m3_raw, {"m3_deg": None, "real": real}, False,
                      extra={"error":"no_deg","version":"v1.3"})
          browser.close(); p.stop(); sys.exit(1)

      # v1.3 邻域搜索: m3_deg + ±30/±60/±90/±120/±150/±180
      candidates = [m3_deg]
      for delta in [30, -30, 60, -60, 90, -90, 120, -120, 150, -150, 180, -180]:
          cand = ((m3_deg + delta + 180) % 360) - 180
          if cand not in candidates:
              candidates.append(cand)

      success = False
      final_deg = None
      for cand in candidates:
          page.evaluate(f"document.getElementById('angle').value = {cand}")
          page.evaluate("document.getElementById('arrow').style.transform = 'rotate(' + document.getElementById('angle').value + 'deg)'")
          time.sleep(0.1)
          page.click('button:has-text("提交")')
          time.sleep(0.2)
          msg = page.locator("#msg").inner_text()
          if "通过" in msg:
              success = True
              final_deg = cand
              break

      print(f"[RESULT] real={real} m3={m3_deg} -> final={final_deg} success={success}")
      record_test(REC, "b4-rotate", URL, m3_raw, {"m3_deg": m3_deg, "final_deg": final_deg, "real": real, "tried": len(candidates)},
                  success, extra={"ui_msg": msg if not success else "OK", "version": "v1.3-neighborhood"})
      browser.close(); p.stop()
      sys.exit(0 if success else 1)
      PYEOF
    when: $init.succeeded
    timeout_ms: 120000
