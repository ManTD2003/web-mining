"""Summarize the follow-up experiments 5-8 (see run_experiments_2.sh) into markdown tables."""
import os
import re
import statistics as st

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'logs')
S3, S5 = ('12345', '1', '2'), ('12345', '1', '2', '3', '4')
SMALL = ('Ali-Display', 'Epinions', 'Food')
BASE = {'Ali-Display': 0.0654, 'Epinions': 0.0566, 'Food': 0.0303}


def run(exp, name):
    p = os.path.join(ROOT, exp, name + '.log')
    if not os.path.exists(p):
        return None
    txt = open(p).read()
    if '\ndone.' not in txt:
        return None
    t = txt.split('===== Test Result')[-1]
    return dict(ndcg=float(re.search(r'ndcg@20 = ([\d.]+)', t).group(1)),
                recall=float(re.search(r'recall@20 = ([\d.]+)', t).group(1)),
                best=int(re.search(r'at (\d+) epoch', t).group(1)),
                stop=int(re.findall(r'EPOCH (\d+)', txt)[-1]),
                valid=max(float(v) for v in re.findall(r'Valid Result: ndcg@20 = ([\d.]+)', txt)), txt=txt)


def row(label, runs, ref=None):
    if any(r is None for r in runs):
        print(f'| {label} | MISSING {sum(r is None for r in runs)} |')
        return None
    v = [r['ndcg'] for r in runs]
    m, s = st.mean(v), (st.stdev(v) if len(v) > 1 else 0)
    d = f'{(m/ref-1)*100:+.1f}%' if ref else ''
    each = ' '.join(f"{r['ndcg']:.4f}/{r['recall']:.4f}@{r['best']}-{r['stop']}" for r in runs)
    print(f'| {label} | {m:.4f} ± {s:.4f} | {d} | {st.mean(r["recall"] for r in runs):.4f} | {each} |')
    return m


H = '| Setting | NDCG@20 | delta | Recall@20 | per seed ndcg/recall@best-stop |\n|---|---|---|---|---|'
print('## Exp 5: Food, always 2000 epochs\n\n' + H)
m5 = row('T=1, 5 seeds (delta vs best baseline)', [run('exp5', f'Food_T1_s{s}') for s in S5], BASE['Food'])
ref = row('T=1', [run('exp5', f'Food_T1_s{s}') for s in S3])
for T in ('0.25', '0.5', '2', 'inf'):
    row(f'T={T}', [run('exp5', f'Food_T{T}_s{s}') for s in S3], ref)

print('\n## Exp 6: beta=0 (delta vs original model)\n\n' + H)
for d in SMALL:
    ref = row(f'{d} original', [run('exp1', f'{d}_T1_s{s}') for s in S3])
    row(f'{d} omega=1, last layer', [run('exp2', f'{d}_Tinf_s{s}') for s in S3], ref)
    row(f'{d} beta=0', [run('exp6', f'{d}_beta0_s{s}') for s in S3], ref)
print('\n## Exp 7: omega at the best epoch (seed 12345)\n')
for d in SMALL:
    r = run('exp7', f'{d}_stats_s12345')
    if r:
        print(f"{d} (test NDCG@20 {r['ndcg']:.4f}, best epoch {r['best']})")
        print('\n'.join(re.findall(r'Omega Stats: (.*)', r['txt'])[-4:]))

print('\n## Exp 8: Ali-Display without duplicates (delta vs original model)\n\n' + H)
ref = row('T=1', [run('exp8', f'Ali-Display-dedup_T1_s{s}') for s in S3])
row('T=inf', [run('exp8', f'Ali-Display-dedup_Tinf_s{s}') for s in S3], ref)
