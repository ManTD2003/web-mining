#!/usr/bin/env bash
# Run TopKGAT on all datasets with the hyperparameters from README.md.
# Usage: bash run_all.sh [dataset ...]   (default: all four)
set -u
cd "$(dirname "$0")"
PY=/home/mantd/miniconda3/envs/topkgat/bin/python
export PYTORCH_CUDA_ALLOC_CONF=expandable_segments:True
mkdir -p logs

declare -A ARGS=(
  [Ali-Display]="--TopKformer_layers=4 --emb_learning_rate=1e-1 --emb_reg_lambda=1e-4"
  [Epinions]="--TopKformer_layers=4 --emb_learning_rate=1e-1 --emb_reg_lambda=1e-4"
  [Food]="--TopKformer_layers=4 --emb_learning_rate=1e-2 --emb_reg_lambda=0"
  [Gowalla]="--TopKformer_layers=3 --emb_learning_rate=1e-1 --emb_reg_lambda=0 --test_batch_size=200 --grad_checkpoint=1"
)

DATASETS=("$@")
[ ${#DATASETS[@]} -eq 0 ] && DATASETS=(Ali-Display Epinions Food Gowalla)

for d in "${DATASETS[@]}"; do
  log=logs/$d.log
  echo "[$(date '+%F %T')] START $d" | tee -a logs/summary.txt
  start=$(date +%s)
  $PY -u code/main.py --data=$d ${ARGS[$d]} > "$log" 2>&1
  rc=$?
  echo "[$(date '+%F %T')] END $d rc=$rc elapsed=$(( $(date +%s) - start ))s" | tee -a logs/summary.txt
  sed -n '/===== Test Result/,$p' "$log" >> logs/summary.txt
done
