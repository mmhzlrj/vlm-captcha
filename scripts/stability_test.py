import subprocess, time
TYPES = ['a1-plain-ocr','a3-arithmetic','a4-icon-select','b1-slider-puzzle','b3-text-click']
N = 3
print(f"=== Stability test: each type x {N} runs ===\n")
for t in TYPES:
    succ = 0
    for i in range(N):
        r = subprocess.run(['python3', '/home/jet/captcha-lab/skills/captcha-bypass/captcha_solver.py', t],
                          capture_output=True, text=True, timeout=120)
        ok = r.returncode == 0 and ('\u2705' in r.stdout or 'success=True' in r.stdout)
        if ok: succ += 1
        time.sleep(0.5)
    pct = 100*succ/N
    print(f"  {t:25s}  {succ}/{N}  ({pct:.0f}%)")
