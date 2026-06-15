#!/usr/bin/env python3
"""Captcha Bypass Skill - 主入口 (Python API + CLI 双模式)
用法：
  CLI: python3 captcha_solver.py <type> [page_url]
       python3 captcha_solver.py auto <page_url>  # 自动识别
  API: from captcha_solver import solve
       solve(type="a1-plain-ocr", page_url="...")
       solve(type="auto", page_url="...")

支持的 type: a1-plain-ocr, a2-distorted-ocr, a3-arithmetic, a4-icon-select,
            b1-slider-puzzle, b3-text-click, b4-rotate, b5-semantic-grid, auto
"""
import sys, os, re, json, time, subprocess, tempfile, argparse
from pathlib import Path

# 路径配置
SCRIPT_DIR = Path(__file__).parent
LAB_DIR = Path("/home/jet/captcha-lab")
LOBSTER_DIR = LAB_DIR / "lobster"
TEST_GROUND = "http://localhost:8765"

# 验证码类型 → lobster yaml 文件 + 测试场 URL
SOLVERS = {
    "a1-plain-ocr":       {"yaml": "a1-plain-ocr-solver.lobster",       "url": f"{TEST_GROUND}/captcha/a1-plain-ocr"},
    "a2-distorted-ocr":   {"yaml": "a2-distorted-ocr-solver.lobster",   "url": f"{TEST_GROUND}/captcha/a2-distorted-ocr"},
    "a3-arithmetic":      {"yaml": "a3-arithmetic-solver.lobster",      "url": f"{TEST_GROUND}/captcha/a3-arithmetic"},
    "a4-icon-select":     {"yaml": "a4-icon-select-solver.lobster",     "url": f"{TEST_GROUND}/captcha/a4-icon-select"},
    "b1-slider-puzzle":   {"yaml": "b1-slider-puzzle-solver.lobster",   "url": f"{TEST_GROUND}/captcha/b1-slider-puzzle"},
    "b3-text-click":      {"yaml": "b3-text-click-solver.lobster",      "url": f"{TEST_GROUND}/captcha/b3-text-click"},
    "b4-rotate":          {"yaml": "b4-rotate-solver.lobster",          "url": f"{TEST_GROUND}/captcha/b4-rotate"},
    "b5-semantic-grid":   {"yaml": "b5-semantic-grid-solver.lobster",   "url": f"{TEST_GROUND}/captcha/b5-semantic-grid"},
}

def detect_type(page_url):
    """根据 URL 自动识别验证码类型（基于特征匹配）。"""
    if not page_url: return None
    pl = page_url.lower()
    for t, info in SOLVERS.items():
        if t in pl or info["url"].replace(TEST_GROUND, "") in pl:
            return t
    # 启发式 fallback
    if 'captcha' in pl:
        if 'plain' in pl or 'ocr' in pl: return 'a1-plain-ocr'
        if 'slider' in pl or 'puzzle' in pl: return 'b1-slider-puzzle'
        if 'rotate' in pl: return 'b4-rotate'
        if 'grid' in pl: return 'b5-semantic-grid'
    return None

def run_lobster(yaml_name, page_url=None):
    """执行 lobster yaml 中的 python solve 块。"""
    yaml_path = LOBSTER_DIR / yaml_name
    if not yaml_path.exists():
        return {"success": False, "error": f"yaml not found: {yaml_path}"}
    content = yaml_path.read_text()
    m = re.search(r'python3 - << \'PYEOF\'\n(.*?)\n      PYEOF', content, re.S)
    if not m:
        return {"success": False, "error": "no python block in yaml"}
    py_code = m.group(1)
    # 去掉 yaml 缩进
    lines = py_code.split('\n')
    py_code = '\n'.join(ln[6:] if ln.startswith(' '*6) else ln for ln in lines)
    # 写临时文件
    with tempfile.NamedTemporaryFile('w', suffix='.py', delete=False) as tf:
        tf.write(py_code)
        tmp = tf.name
    try:
        bash_cmd = f'. ~/.captcha-env && python3 -u {tmp}'
        r = subprocess.run(['bash', '-c', bash_cmd], capture_output=True, text=True, timeout=300)
        return {
            "success": r.returncode == 0,
            "stdout": r.stdout,
            "stderr": r.stderr,
            "returncode": r.returncode,
        }
    finally:
        os.unlink(tmp)

def solve(ctype=None, page_url=None, auto_detect=True, verbose=False):
    """主入口 - 求解验证码。
    Args:
        ctype: 验证码类型 (a1/a2/.../b5/auto)
        page_url: 验证码页面 URL
        auto_detect: True 时根据 URL 自动识别
    Returns:
        dict: {success, type, message, ...}
    """
    # 类型解析
    if ctype == "auto" or (ctype is None and auto_detect):
        detected = detect_type(page_url)
        if not detected:
            return {"success": False, "error": f"cannot auto-detect type from url: {page_url}"}
        ctype = detected
    if ctype not in SOLVERS:
        return {"success": False, "error": f"unknown type: {ctype}. Available: {list(SOLVERS.keys())}"}
    info = SOLVERS[ctype]
    target_url = page_url or info["url"]
    # 跑 lobster
    result = run_lobster(info["yaml"], target_url)
    result["type"] = ctype
    result["url"] = target_url
    if verbose:
        result["stdout_tail"] = result.get("stdout", "")[-500:]
    return result

def list_types():
    return list(SOLVERS.keys())

def main():
    ap = argparse.ArgumentParser(description="Captcha Bypass Solver")
    ap.add_argument("type", nargs="?", default=None, help="captcha type or 'auto'")
    ap.add_argument("url", nargs="?", help="captcha page url (optional)")
    ap.add_argument("-v", "--verbose", action="store_true")
    ap.add_argument("--list", action="store_true", help="list all supported types")
    args = ap.parse_args()
    if args.list:
        print("Supported captcha types:")
        for t, info in SOLVERS.items():
            print(f"  {t:25s}  test: {info['url']}")
        return
    if not args.type:
        ap.print_help()
        return
    result = solve(ctype=args.type, page_url=args.url, verbose=args.verbose)
    if args.verbose:
        print(json.dumps(result, ensure_ascii=False, indent=2))
    else:
        status = "✅" if result.get("success") else "❌"
        print(f"{status} type={result.get('type')} url={result.get('url')}")
        if result.get("stdout"):
            print("--- last 5 lines of stdout ---")
            print('\n'.join(result["stdout"].split('\n')[-5:]))
        if not result.get("success"):
            print(f"err: {result.get('error') or result.get('stderr','')[:200]}")

if __name__ == "__main__":
    main()
