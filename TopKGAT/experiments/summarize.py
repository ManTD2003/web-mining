"""Summarize experiments 1, 2, 4 from experiments/logs into markdown tables."""
import glob
import os
import re
import statistics as st
from collections import defaultdict

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'logs')
DATASETS = ['Ali-Display', 'Epinions', 'Food', 'Gowalla']
# Table 2 of the paper: (NDCG@20, Recall@20)
PAPER = {'Ali-Display': (0.0689, 0.1266), 'Epinions': (0.0592, 0.0962),
         'Food': (0.0312, 0.0508), 'Gowalla': (0.1189, 0.1660)}
BEST_BASELINE = {'Ali-Display': (0.0654, 0.1216), 'Epinions': (0.0566, 0.0922),
                 'Food': (0.0303, 0.0499), 'Gowalla': (0.1175, 0.1642)}


def parse(path):
    txt = open(path).read()
    if '\ndone.' not in txt:
        return None
    test = txt.split('===== Test Result')[-1]
    nd = float(re.search(r'ndcg@20 = ([\d.]+)', test).group(1))
    rc = float(re.search(r'recall@20 = ([\d.]+)', test).group(1))
    best_ep = int(re.search(r'at (\d+) epoch', test).group(1))
    valid = max(float(v) for v in re.findall(r'Valid Result: ndcg@20 = ([\d.]+)', txt))
    return dict(ndcg=nd, recall=rc, valid=valid, best_epoch=best_ep)


def collect(exp):
    res = defaultdict(list)  # (dataset, setting) -> list of runs
    for f in glob.glob(os.path.join(ROOT, exp, '*.log')):
        m = re.match(r'(.+)_(.+)_s(\d+)\.log$', os.path.basename(f))
        r = parse(f)
        if m and r:
            res[(m.group(1), m.group(2))].append(r)
    return res


def ms(xs, key):
    v = [x[key] for x in xs]
    return (st.mean(v), st.stdev(v) if len(v) > 1 else 0.0)


def fmt(m, s):
    return f'{m:.4f} ± {s:.4f}'


exp1, exp2, exp4 = collect('exp1'), collect('exp2'), collect('exp4')

print('## Exp 1: seed variance (TopKGAT, original setting)\n')
print('| Dataset | runs | NDCG@20 | Recall@20 | paper NDCG / Recall | best baseline NDCG / Recall | (mean−baseline)/std NDCG | runs ≤ baseline (NDCG) |')
print('|---|---|---|---|---|---|---|---|')
for d in DATASETS:
    runs = exp1.get((d, 'T1'), [])
    if not runs:
        continue
    (nm, ns), (rm, rs) = ms(runs, 'ndcg'), ms(runs, 'recall')
    b = BEST_BASELINE[d]
    z = (nm - b[0]) / ns if ns > 0 else float('nan')
    below = sum(r['ndcg'] <= b[0] for r in runs)
    print(f'| {d} | {len(runs)} | {fmt(nm, ns)} | {fmt(rm, rs)} | {PAPER[d][0]:.4f} / {PAPER[d][1]:.4f} | '
          f'{b[0]:.4f} / {b[1]:.4f} | {z:.1f} | {below}/{len(runs)} |')

print('\n## Exp 2: sharpness of omega(x/T)  (T=1 original, T=inf → omega≡1; seeds 12345,1,2)\n')
print('| Dataset | T | NDCG@20 | Recall@20 | Δ NDCG vs T=1 | best epoch (mean) |')
print('|---|---|---|---|---|---|')
for d in DATASETS:
    # T=1 reference: same seeds (12345,1,2) taken from exp1
    ref = []
    for s in ('12345', '1', '2'):
        p = os.path.join(ROOT, 'exp1', f'{d}_T1_s{s}.log')
        r = parse(p) if os.path.exists(p) else None
        if r:
            ref.append(r)
    rows = [('1', ref)] + [(T, exp2.get((d, f'T{T}'), [])) for T in ('0.25', '0.5', '2', 'inf')]
    ref_n = ms(ref, 'ndcg')[0] if ref else None
    for T, runs in sorted(rows, key=lambda x: float(x[0])):
        if not runs:
            continue
        (nm, ns), (rm, rs) = ms(runs, 'ndcg'), ms(runs, 'recall')
        delta = f'{(nm / ref_n - 1) * 100:+.1f}%' if ref_n else ''
        ep = st.mean(r['best_epoch'] for r in runs)
        print(f'| {d} | {T} | {fmt(nm, ns)} | {fmt(rm, rs)} | {delta} | {ep:.0f} |')

print('\n## Exp 4: sampled softmax loss (64 negatives/user) vs BPR\n')
print('Tau sweep (seed 12345; selection by best validation NDCG@20):\n')
print('| Dataset | tau | valid NDCG@20 | test NDCG@20 | test Recall@20 |')
print('|---|---|---|---|---|')
for d in DATASETS[:3]:
    for tau in ('0.1', '0.3', '1', '3', '10'):
        p = os.path.join(ROOT, 'exp4', f'{d}_ssm{tau}_s12345.log')
        r = parse(p) if os.path.exists(p) else None
        if r:
            print(f"| {d} | {tau} | {r['valid']:.4f} | {r['ndcg']:.4f} | {r['recall']:.4f} |")
print('\nBest tau, 3 seeds (12345,1,2) vs BPR on the same seeds:\n')
print('| Dataset | loss | NDCG@20 | Recall@20 | Δ NDCG vs BPR |')
print('|---|---|---|---|---|')
best_file = os.path.join(ROOT, 'exp4', 'best_tau.txt')
best = dict(l.split(' best tau = ') for l in open(best_file).read().strip().splitlines()) if os.path.exists(best_file) else {}
for d in DATASETS[:3]:
    ref = [parse(os.path.join(ROOT, 'exp1', f'{d}_T1_s{s}.log')) for s in ('12345', '1', '2')]
    ref = [r for r in ref if r]
    if not ref:
        continue
    print(f"| {d} | BPR (original) | {fmt(*ms(ref, 'ndcg'))} | {fmt(*ms(ref, 'recall'))} | |")
    if d in best:
        runs = exp4.get((d, f'ssm{best[d].strip()}'), [])
        if runs:
            nm = ms(runs, 'ndcg')[0]
            print(f"| {d} | SSM tau={best[d].strip()} ({len(runs)} runs) | {fmt(*ms(runs, 'ndcg'))} | {fmt(*ms(runs, 'recall'))} | "
                  f"{(nm / ms(ref, 'ndcg')[0] - 1) * 100:+.1f}% |")
