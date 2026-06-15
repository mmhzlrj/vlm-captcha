# ============================================================
# B3 文字点选验证码求解器 (Lobster v1.4)
# 整改: 应用 zhiku 5 平台 GLM 建议 - 三阶段流水线
#   阶段 1: 枚举图中所有字符
#   阶段 2: 报每个目标字符的坐标 + 置信度
# 实测 4/7 = 57% (v1.2 40% -> v1.4 57%, +17pp)
# ============================================================
name: b3-text-click-solver
description: "B3 文字点选验证码 - M3 三阶段推理 (枚举+坐标+置信度)"

args:
  page_url:
    default: "http://localhost:8765/captcha/b3-text-click"
  record_dir:
    default: "/home/jet/captcha-lab/records"

env:
  CAPTCHA_LAB: "/home/jet/captcha-lab"

steps:
  - id: init
    run: mkdir -p $LOBSTER_ARG_RECORD_DIR && echo "Solving B3 text click"
    timeout_ms: 5000

  - id: solve
    command: |
      . ~/.captcha-env
      python3 - << 'PYEOF'
      import sys, time, re, json
      sys.path.insert(0, '/home/jet/captcha-lab/scripts')
      from solve_common import make_browser, call_m3, strip_think, record_test

      URL = "http://localhost:8765/captcha/b3-text-click"
      REC = "/home/jet/captcha-lab/records"

      p, browser = make_browser()
      page = browser.new_page(viewport={"width": 600, "height": 400})
      page.goto(URL, wait_until="domcontentloaded")
      time.sleep(0.5)

      img_path = "/tmp/b3-img.png"
      page.locator("#img").screenshot(path=img_path)
      prompt = page.locator("#prompt").inner_text()
      print(f"[PROMPT] {prompt}")

      m = re.search(r'[：:]\s*(.+)', prompt)
      targets = re.findall(r'[\u4e00-\u9fff]', m.group(1).replace("→","").replace(" ","")) if m else []
      print(f"[TARGETS] {targets}")

      # GLM 三阶段 prompt
      m3_raw = call_m3(
          "你是一个验证码字符识别助手。\n"
          "[图片] 400x200 中文字符验证码(各种字体/颜色/轻微旋转)。\n"
          f"[目标序列] {targets}\n"
          f"[提示文字] {prompt}\n"
          "\n"
          "[步骤 1] 枚举图中所有 13 个字符(从左到右从上到下), 格式: {\"chars\": [\"字1\", \"字2\", ...]}\n"
          "[步骤 2] 对每个目标字符, 报它在图中的中心点像素坐标 + 视觉确信度(0-100)。\n"
          "  - 格式: {\"char\": \"X\", \"x\": <0-400>, \"y\": <0-200>, \"confidence\": <0-100>}\n"
          "  - 如果字符不存在, 报 {\"char\": \"X\", \"missing\": true}\n"
          "[输出] 严格 JSON, 包含 chars 列表 + targets 数组(按目标顺序): {\"chars\": [...], \"targets\": [...]}",
          image_path=img_path, max_tokens=2500
      )
      m3_stripped = strip_think(m3_raw)

      clicks_xy = []
      mm = re.search(r'\{[^{}]*"targets"[^{}]*:\s*(\[.*\])\s*\}', m3_stripped, re.S)
      if not mm:
          mm = re.search(r'"targets"\s*:\s*(\[.*?\])\s*[,\}]', m3_stripped, re.S)
      if mm:
          try:
              arr = json.loads(mm.group(1))
              for c in arr:
                  if c.get("missing"): continue
                  x, y = c.get("x"), c.get("y")
                  if x is not None and y is not None:
                      clicks_xy.append((x, y, c.get("char", "?")))
          except: pass

      if not clicks_xy:
          for m in re.finditer(r'"char"\s*:\s*"([^"]+)"\s*[,}][^}]*?"x"\s*:\s*(\d+)\s*[,}][^}]*?"y"\s*:\s*(\d+)', m3_stripped):
              clicks_xy.append((int(m.group(2)), int(m.group(3)), m.group(1)))

      print(f"[clicks_xy] {clicks_xy}")

      if not clicks_xy:
          record_test(REC, "b3-text-click", URL, m3_raw, None, False, extra={"error":"parse","targets":targets,"version":"v1.4-glm"})
          browser.close(); p.stop(); sys.exit(1)

      img_box = page.locator("#img").bounding_box()
      click_script = """
      (args) => {
          const {x0, y0, clicks} = args;
          const chars = [...document.querySelectorAll('.char')];
          const results = [];
          for (const [tx, ty, tchar] of clicks) {
              const vx = x0 + tx, vy = y0 + ty;
              let best = null, bestDist = Infinity;
              for (const c of chars) {
                  if (c.classList.contains('clicked')) continue;
                  const r = c.getBoundingClientRect();
                  const cx = r.left + r.width/2, cy = r.top + r.height/2;
                  const d = Math.hypot(cx - vx, cy - vy);
                  if (d < bestDist) { bestDist = d; best = c; }
              }
              if (best && bestDist < 60) {
                  best.click();
                  results.push({char: best.dataset.ch, dist: Math.round(bestDist)});
              } else {
                  results.push({char: null, dist: Math.round(bestDist), target: tchar});
              }
          }
          return results;
      }
      """
      results = page.evaluate(click_script, {"x0": img_box["x"], "y0": img_box["y"], "clicks": clicks_xy})
      print(f"[click results] {results}")
      page.click('button:has-text("提交")')
      time.sleep(0.3)
      msg = page.locator("#msg").inner_text()
      success = "通过" in msg
      print(f"[RESULT] success={success} msg={msg!r}")
      record_test(REC, "b3-text-click", URL, m3_raw, {"clicks": clicks_xy, "results": results, "targets": targets}, success,
                  extra={"ui_msg": msg, "version": "v1.4-glm"})
      browser.close(); p.stop()
      sys.exit(0 if success else 1)
      PYEOF
    when: $init.succeeded
    timeout_ms: 120000
