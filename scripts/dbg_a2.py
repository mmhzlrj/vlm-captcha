import sys, re, subprocess, tempfile, os

yaml_path = '/home/jet/captcha-lab/lobster/a2-distorted-ocr-solver.lobster'
with open(yaml_path) as f: content = f.read()
m = re.search(r'python3 - << \'PYEOF\'\n(.*?)\n      PYEOF', content, re.S)
py_code = m.group(1)
# 别 strip 缩进，保留原 6 空格
# 但 m3_clean 行是 6 空格
# 我们在 m3_clean 那行后插入一行 (6 空格缩进)

# 找 "m3_clean = m3_clean.replace" 之后插入
target = 'm3_clean = m3_clean.replace("\`\`\`", "").strip()\n      print(f"[M3] {m3_clean!r}")'
insert_after = 'm3_clean = m3_clean.replace("\`\`\`", "").strip()\n      print(f"[DBG] m3_raw={m3_raw!r}", flush=True)\n      print(f"[M3] {m3_clean!r}")'
if target in py_code:
    py_code = py_code.replace(target, insert_after)
    print("[OK] inserted debug", flush=True)
else:
    print("[FAIL] target not found", flush=True)
    # debug
    for i, ln in enumerate(py_code.split('\n')):
        if 'm3_clean' in ln: print(f"line {i}: {ln!r}")

with tempfile.NamedTemporaryFile('w', suffix='.py', delete=False) as tf:
    tf.write(py_code); tmp = tf.name
r = subprocess.run(['bash','-c',f'. ~/.captcha-env && python3 -u {tmp}'], capture_output=True, text=True, timeout=120)
os.unlink(tmp)
print('STDOUT:')
print(r.stdout[-1500:])
print('STDERR:')
print(r.stderr[-500:])
