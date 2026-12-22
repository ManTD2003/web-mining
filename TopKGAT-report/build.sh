#!/usr/bin/env bash
# Build DoAn.pdf bằng tectonic (conda env "texenv"). Trên Overleaf: tải cả thư mục lên, chọn pdfLaTeX, file chính DoAn.tex.
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TECTONIC="${TECTONIC:-$HOME/miniconda3/envs/texenv/bin/tectonic}"
[ -x "$TECTONIC" ] || { echo "Không thấy tectonic: $TECTONIC"; exit 1; }
BUILD="$(mktemp -d)"; trap 'rm -rf "$BUILD"' EXIT
cp -r "$DIR"/. "$BUILD"/; cd "$BUILD"; rm -f DoAn.pdf
if "$TECTONIC" --keep-logs DoAn.tex > build.out 2>&1; then
  cp DoAn.pdf "$DIR/DoAn.pdf"
  grep -hE 'Overfull .hbox|undefined|multiply' DoAn.log | sort -u | head -20 || true
  echo "OK -> $DIR/DoAn.pdf"
else
  grep -hE '^error|^!|^l\.[0-9]+' build.out DoAn.log 2>/dev/null | head -30 || tail -30 build.out
  exit 1
fi
