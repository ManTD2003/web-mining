#!/usr/bin/env bash
# Follow-up experiments:
#   exp5: Food without early stopping (always 2000 epochs)
#   exp6: threshold beta fixed at 0
#   exp7: distribution of omega after training
#   exp8: Ali-Display without duplicate pairs
# Logs: experiments/logs/<exp>/<dataset>_<setting>_s<seed>.log
set -u
cd "$(dirname "$0")/.."
PY=${PY:-/home/mantd/miniconda3/envs/topkgat/bin/python}
export PYTORCH_CUDA_ALLOC_CONF=expandable_segments:True
L=experiments/logs
mkdir -p $L/exp5 $L/exp6 $L/exp7 $L/exp8
declare -A LR=([Ali-Display]=1e-1 [Ali-Display-dedup]=1e-1 [Epinions]=1e-1 [Food]=1e-2)
declare -A REST=(
  [Ali-Display]="--TopKformer_layers=4 --emb_reg_lambda=1e-4"
  [Ali-Display-dedup]="--TopKformer_layers=4 --emb_reg_lambda=1e-4"
  [Epinions]="--TopKformer_layers=4 --emb_reg_lambda=1e-4"
  [Food]="--TopKformer_layers=4 --emb_reg_lambda=0"
)
job() {  # job <logfile> <dataset> <extra args...>
  local log=$1 d=$2; shift 2
  echo "$log $PY -u code/main.py --data=$d --emb_learning_rate=${LR[$d]} ${REST[$d]} $*"
}
run_queue() {
  xargs -P "$1" -L 1 bash -c 'log=$0; grep -qs "^done\." "$log" && exit 0; "$@" > "$log" 2>&1 || echo "FAILED: $log" >&2'
}
S3="12345 1 2"
echo "[$(date '+%F %T')] small datasets"
{
  for s in 12345 1 2 3 4; do job $L/exp5/Food_T1_s$s.log Food --seed=$s --stopping_step=1000; done
  for s in $S3; do
    for T in 0.25 0.5 2 inf; do job $L/exp5/Food_T${T}_s$s.log Food --seed=$s --stopping_step=1000 --omega_temp=$T; done
  done
  for d in Ali-Display Epinions Food; do
    for s in $S3; do
      job $L/exp6/${d}_beta0_s$s.log $d --seed=$s --beta_zero=1
    done
    job $L/exp7/${d}_stats_s12345.log $d --seed=12345 --omega_stats=1
  done
  for s in $S3; do
    job $L/exp8/Ali-Display-dedup_T1_s$s.log Ali-Display-dedup --seed=$s
    job $L/exp8/Ali-Display-dedup_Tinf_s$s.log Ali-Display-dedup --seed=$s --omega_temp=inf
  done
} | run_queue "${WORKERS:-3}"
echo "[$(date '+%F %T')] all done"
