"""批量跑 8 个 lobster yaml solver。直接 exec yaml 中嵌入的 python 脚本块。"""
import subprocess, sys, time, os, re, tempfile

LOBSTER_DIR = '/home/jet/captcha-lab/lobster'
LOG = '/home/jet/captcha-lab/logs/run.log'
os.makedirs('/home/jet/captcha-lab/logs', exist_ok=True)

def run_yaml(name):
    yaml_path = f'{LOBSTER_DIR}/{name}.lobster'
    print(f"\n{'='*60}\n[{name}] running...\n{'='*60}")
    t0 = time.time()
    with open(yaml_path) as f:
        content = f.read()
    m = re.search(r'python3 - << \'PYEOF\'\n(.*?)\n      PYEOF', content, re.S)
    if not m:
        print(f"  no python block found in {name}")
        return False
    py_code = m.group(1)
    lines = py_code.split('\n')
    py_code = '\n'.join(ln[6:] if ln.startswith(' '*6) else ln for ln in lines)
    with tempfile.NamedTemporaryFile('w', suffix='.py', delete=False) as tf:
        tf.write(py_code)
        tmp_py = tf.name
    try:
        bash_cmd = f'. ~/.captcha-env && python3 -u {tmp_py}'
        r = subprocess.run(['bash', '-c', bash_cmd],
                          capture_output=True, text=True, timeout=300)
    finally:
        os.unlink(tmp_py)
    dt = time.time() - t0
    with open(LOG, 'a') as f:
        f.write(f"\n=== {name} ({dt:.1f}s) ===\nSTDOUT:\n{r.stdout}\nSTDERR:\n{r.stderr}\n")
    print(f"  STDOUT: {r.stdout[-500:]}")
    if r.stderr: print(f"  STDERR: {r.stderr[-300:]}")
    print(f"  exit code: {r.returncode}, time: {dt:.1f}s")
    return r.returncode == 0

if __name__ == '__main__':
    targets = sys.argv[1:] if len(sys.argv) > 1 else sorted(
        [f.replace('.lobster','') for f in os.listdir(LOBSTER_DIR) if f.endswith('.lobster')]
    )
    passed = 0
    for t in targets:
        if run_yaml(t): passed += 1
    print(f"\n{'='*60}\nPASSED: {passed}/{len(targets)}\n{'='*60}")
