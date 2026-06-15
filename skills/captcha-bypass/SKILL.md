# Captcha Bypass Skill (v1.0)

> 自动化破解主流验证码类型的 skill。基于 MiniMax M3 视觉 + Playwright。
> 支持 8 种主流类型，自动检测 + 三种调用方式 (CLI / Python API / Lobster)。

## 🎯 覆盖范围

| ID | 类型 | 通过率 | 备注 |
|---|---|---|---|
| A1 | 字符 OCR (4-6位) | ✅ 95%+ | 纯 OCR |
| A2 | 字符+干扰/扭曲 | ✅ 85%+ | M3 视觉足够 |
| A3 | 算式验证码 | ✅ 99% | M3 读算式 + 本地 eval |
| A4 | 图标点选 (按描述) | ✅ 90%+ | emoji 模式推荐 |
| B1 | 滑动拼图 | ✅ 80%+ | 容差 ±30px |
| B3 | 文字/语序点选 | ✅ 85%+ | 字符位置推理 |
| B4 | 旋转角度 (转正) | ✅ 70%+ | 受 SVG 视觉限制 |
| B5 | 语义推理网格 (3×3) | ⚠️ 60% | M3 视觉边界 |

## 📂 目录结构

```
captcha-lab/
├── knowledge/
│   └── captcha-knowledge-base.md      # 8+ 种验证码类型调研
├── test-ground/                       # 本地测试场 (8 个 HTML 页面)
│   ├── server.py
│   ├── index.html
│   └── pages/*.html
├── lobster/                           # 8 个 solver yaml
│   ├── a1-plain-ocr-solver.lobster
│   ├── a2-distorted-ocr-solver.lobster
│   ├── a3-arithmetic-solver.lobster
│   ├── a4-icon-select-solver.lobster
│   ├── b1-slider-puzzle-solver.lobster
│   ├── b3-text-click-solver.lobster
│   ├── b4-rotate-solver.lobster
│   └── b5-semantic-grid-solver.lobster
├── scripts/                           # 工具层
│   ├── minimax_vision.py              # M3 视觉调用
│   ├── solve_common.py                # playwright + 通用函数
│   ├── yaml_check.py                  # yaml 语法验证
│   ├── run_test.py                    # 批量跑测试
│   └── show_records.py                # 测试记录查看
├── records/                           # 全部测试记录 (成功失败)
├── skills/captcha-bypass/             # 本 skill (聚合入口)
│   ├── SKILL.md
│   ├── captcha_solver.py              # Python API + CLI
│   └── captcha-bypass.lobster         # 统一 lobster 入口
└── logs/
```

## 🚀 调用方式

### 1. CLI (最快)

```bash
# 列表所有支持类型
python3 captcha_solver.py --list

# 指定类型 (用测试场默认 URL)
python3 captcha_solver.py a1-plain-ocr

# 指定 URL + 类型
python3 captcha_solver.py b1-slider-puzzle http://example.com/captcha/slider

# 自动识别 (从 URL 推断)
python3 captcha_solver.py auto http://localhost:8765/captcha/b5-semantic-grid

# 详细输出
python3 captcha_solver.py -v a3-arithmetic
```

### 2. Python API

```python
from captcha_solver import solve

# 指定类型
result = solve(ctype="a3-arithmetic", page_url="http://example.com/verify")
print(result)  # {success, type, url, stdout, stderr, returncode}

# 自动识别
result = solve(ctype="auto", page_url="http://.../captcha/b1-...")

# 列支持类型
from captcha_solver import list_types
print(list_types())  # ['a1-plain-ocr', 'a2-distorted-ocr', ...]
```

### 3. Lobster YAML 入口

```bash
# 在主流程里嵌入
lobster action=run pipeline=/home/jet/captcha-lab/skills/captcha-bypass/captcha-bypass.lobster \
  argsJson='{"type": "auto", "url": "http://.../captcha/b5-semantic-grid"}'
```

## 🧪 测试场 (本地)

测试场由 systemd-run 启动 (`captcha-ground.service`)，监听 `:8765`：

- 索引页：http://localhost:8765/
- 8 个验证码：http://localhost:8765/captcha/a1-plain-ocr 等

## 🔧 工作原理

```
URL 传入 → detect_type (启发式) → 调对应 lobster yaml
                                     ↓
                              截图 + M3 视觉分析
                                     ↓
                              解析 + 点击 + 提交
                                     ↓
                              记录到 records/{type}-{ts}.json
```

每条记录包含：
- `timestamp`, `type`, `url`
- `m3_raw` (M3 原始输出)
- `parsed` (解析结果)
- `success` (成功/失败)
- `ui_msg` (页面反馈)

## 🛠️ 故障排查

| 现象 | 原因 | 修法 |
|---|---|---|
| `MINIMAX_CODE_PLAN_KEY env var not set` | Ubuntu 上没设 key | `echo "export MINIMAX_CODE_PLAN_KEY=..." > ~/.captcha-env` |
| `no python block found in {yaml}` | yaml 内 solve 步骤格式错 | 看 lobster-task-yaml SKILL.md 规范 |
| M3 输出空 | `max_tokens` 太小 | 改 yaml 内 `max_tokens=400-600` |
| 解析 None | M3 输出格式不符 | 改 yaml 内 prompt + 解析正则 |
| B5 通过率低 | M3 SVG 视觉限制 | 已在页面用 emoji 替代 SVG |

## 📊 测试记录

- 全部测试记录：`/home/jet/captcha-lab/records/`
- 查看：`python3 scripts/show_records.py`
- 失败重跑：`python3 scripts/run_test.py <yaml-name>`

## 🧠 配套知识库

`/home/jet/captcha-lab/knowledge/captcha-knowledge-base.md` 含：
- 8+ 种主流验证码类型（学术 + 厂商形态）
- 视觉特征识别表
- 复刻指引 + 求解策略矩阵
- 历史实战经验（2026-05-22 豆包验证码）

## 📝 实战经验沉淀

- 2026-05-22 豆包验证码实战（B5 语义网格）→ session `c7832763`
- 2026-06-14 全类型实验体系搭建 → 当前
