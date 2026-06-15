import json, os, glob
recs = sorted(glob.glob('/home/jet/captcha-lab/records/*.json'))
print(f"Total records: {len(recs)}")
print()
for r in recs:
    d = json.load(open(r))
    name = os.path.basename(r)
    typ = d.get('type','?')
    ok = d.get('success')
    parsed = str(d.get('parsed'))[:60]
    m3len = len(str(d.get('m3_raw','')))
    print(f"{name}  type={typ}  success={ok}  parsed={parsed!r}  m3_len={m3len}")
