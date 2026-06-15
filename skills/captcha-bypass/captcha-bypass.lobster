# ============================================================
# Captcha Bypass Master Lobster (v1.0)
# 统一入口 - 自动识别类型 + 调对应 solver
# ============================================================
name: captcha-bypass
description: "验证码破解统一入口 - 8 种主流类型 + 自动识别"

args:
  type:
    default: "auto"
    description: "验证码类型: a1/a2/a3/a4/b1/b3/b4/b5/auto"
  url:
    default: ""
    description: "验证码页面 URL (auto 模式必填)"

env:
  CAPTCHA_LAB: "/home/jet/captcha-lab"
  PYTHONUNBUFFERED: "1"

steps:
  - id: detect
    command: |
      . ~/.captcha-env
      if [ -z "$LOBSTER_ARG_URL" ]; then
        echo "[AUTO] no url, defaulting to test ground for type $LOBSTER_ARG_TYPE"
      else
        echo "[AUTO] url=$LOBSTER_ARG_URL"
      fi
      # 调主入口
      cd $CAPTCHA_LAB/skills/captcha-bypass
      python3 captcha_solver.py "$LOBSTER_ARG_TYPE" "$LOBSTER_ARG_URL" 2>&1 | tail -10
    timeout_ms: 300000
