import yaml, os, sys
d = '/home/jet/captcha-lab/lobster'
ok = err = 0
for f in sorted(os.listdir(d)):
    if not f.endswith('.lobster'): continue
    p = os.path.join(d, f)
    try:
        doc = yaml.safe_load(open(p))
        steps = len(doc.get('steps', []))
        print(f"OK   {f}  ({steps} steps)")
        ok += 1
    except Exception as e:
        print(f"FAIL {f}  {e}")
        err += 1
print(f"\nTotal: ok={ok} err={err}")
sys.exit(0 if err == 0 else 1)
