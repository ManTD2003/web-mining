#!/usr/bin/env bash
# Extra experiments for TopKGAT:
#   exp1: seed variance (5 seeds, 4 datasets)
#   exp2: sharpness of the bell-shaped attention omega(x/T)
#   exp4: sampled softmax loss instead of BPR (tau chosen on validation NDCG@20)
# Logs: experiments/logs/<exp>/<dataset>_<setting>_s<seed>.log
set -u
cd "$(dirname "$0")/.."
PY=/home/mantd/miniconda3/envs/topkgat/bin/python
export PYTORCH_CUDA_ALLOC_CONF=expandable_segments:True
L=experiments/logs
mkdir -p $L/exp1 $L/exp2 $L/exp4
WORKERS=${WORKERS:-3}

declare -A ARGS=(
  [Ali-Display]="--TopKformer_layers=4 --emb_learning_rate=1e-1 --emb_reg_lambda=1e-4"
  [Epinions]="--TopKformer_layers=4 --emb_learning_rate=1e-1 --emb_reg_lambda=1e-4"
  [Food]="--TopKformer_layers=4 --emb_learning_rate=1e-2 --emb_reg_lambda=0"
  [Gowalla]="--TopKformer_layers=3 --emb_learning_rate=1e-1 --emb_reg_lambda=0 --test_batch_size=200 --grad_checkpoint=1"
)
SMALL=(Ali-Display Epinions Food)

# job line: <logfile> <dataset> <extra args...>
run_job() {
  local log=$1 d=$2; shift 2
  [ -f "$log" ] && grep -q "^done\." "$log" && return 0   # skip finished runs (resumable)
  $PY -u code/main.py --data=$d ${ARGS[$d]} "$@" > "$log" 2>&1 || echo "FAILED: $log" >&2
}
export -f run_job; export PY; export ARGS_SER=$(declare -p ARGS)
run_queue() {  # reads job lines on stdin, runs WORKERS in parallel
  xargs -P "$WORKERS" -L 1 bash -c 'eval "$ARGS_SER"; run_job "$@"' _
}
best_valid() { grep "Valid Result: ndcg@20" "$1" | awk '{print $5}' | sort -g | tail -1; }

echo "[$(date '+%F %T')] phase 1: small-dataset jobs"
{
  for d in "${SMALL[@]}"; do
    for s in 12345 1 2 3 4; do echo "$L/exp1/${d}_T1_s$s.log $d --seed=$s"; done
    for T in 0.25 0.5 2 inf; do for s in 12345 1 2; do echo "$L/exp2/${d}_T${T}_s$s.log $d --seed=$s --omega_temp=$T"; done; done
    for tau in 0.1 0.3 1 3 10; do echo "$L/exp4/${d}_ssm${tau}_s12345.log $d --seed=12345 --loss=ssm --ssm_tau=$tau"; done
  done
} | run_queue

echo "[$(date '+%F %T')] phase 2: ssm with best tau (by validation) on 2 more seeds"
for d in "${SMALL[@]}"; do
  best=$(for tau in 0.1 0.3 1 3 10; do echo "$(best_valid $L/exp4/${d}_ssm${tau}_s12345.log) $tau"; done | sort -g | tail -1 | awk '{print $2}')
  echo "$d best tau = $best" | tee -a $L/exp4/best_tau.txt >&2
  for s in 1 2; do echo "$L/exp4/${d}_ssm${best}_s$s.log $d --seed=$s --loss=ssm --ssm_tau=$best"; done
done | run_queue

echo "[$(date '+%F %T')] phase 3: Gowalla seeds (one at a time, needs most of the GPU)"
cp -n logs/Gowalla.log $L/exp1/Gowalla_T1_s12345.log 2>/dev/null
for s in 1 2 3 4; do echo "$L/exp1/Gowalla_T1_s$s.log Gowalla --seed=$s"; done | WORKERS=1 run_queue

echo "[$(date '+%F %T')] phase 4: Gowalla with constant omega (T=inf)"
for s in 12345 1 2; do echo "$L/exp2/Gowalla_Tinf_s$s.log Gowalla --seed=$s --omega_temp=inf"; done | WORKERS=1 run_queue

echo "[$(date '+%F %T')] all done"
