import sys, re, subprocess, tempfile, os

yaml_path = '/home/jet/captcha-lab/lobster/a2-distorted-ocr-solver.lobster'
with open(yaml_path) as f: content = f.read()
m = re.search(r'python3 - << \'PYEOF\'\n(.*?)\n      PYEOF', content, re.S)
py_code = m.group(1)
lines = py_code.split('\n')
py_code = '\n'.join(ln[6:] if ln.startswith(' '*6) else ln for ln in lines)

# insert debug before m3_clean
py_code = py_code.replace('m3_clean = re.sub', 'print(f"[DEBUG full m3_raw]: {m3_raw!r}", flush=True)\n      m3_clean = re.sub')

with tempfile.NamedTemporaryFile('w', suffix='.py', delete=False) as tf:
    tf.write(py_code); tmp = tf.name
r = subprocess.run(['bash','-c',f'. ~/.captcha-env && python3 -u {tmp}'], capture_output=True, text=True, timeout=120)
os.unlink(tmp)
print('STDOUT:')
print(r.stdout)
print('STDERR:')
print(r.stderr)
