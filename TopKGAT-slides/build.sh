#!/usr/bin/env bash
# Build main.pdf bằng tectonic (conda env "texenv"), không cần TeX Live/biber.
# Dùng: ./build.sh          -> tạo main.pdf trong thư mục này
#
# tectonic không có biber, nên script build trên một bản copy tạm và đổi
# backend=biber -> bibtex chỉ trong bản copy; main.tex gốc giữ nguyên
# (vẫn build được bằng latexmk/LuaLaTeX hoặc Overleaf).
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TECTONIC="${TECTONIC:-$HOME/miniconda3/envs/texenv/bin/tectonic}"
[ -x "$TECTONIC" ] || { echo "Không thấy tectonic: $TECTONIC (conda create -n texenv -c conda-forge tectonic)"; exit 1; }

BUILD="$(mktemp -d)"
trap 'rm -rf "$BUILD"' EXIT

# fontconfig: dùng font Lato + TeX Gyre Adventor trong .fonts/
mkdir -p "$DIR/.fonts/cache"
cat > "$BUILD/fonts.conf" <<EOF
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <dir>$DIR/.fonts</dir>
  <include ignore_missing="yes">/etc/fonts/fonts.conf</include>
  <cachedir>$DIR/.fonts/cache</cachedir>
</fontconfig>
EOF

mkdir "$BUILD/src"
cp -r "$DIR"/. "$BUILD/src/"
cd "$BUILD/src"
sed -i 's/backend=biber/backend=bibtex/' main.tex

echo "Đang build (lần đầu có thể lâu vì tectonic tải gói)..."
if FONTCONFIG_FILE="$BUILD/fonts.conf" "$TECTONIC" --keep-logs main.tex > build.out 2>&1; then
  cp main.pdf "$DIR/main.pdf"
  grep -h 'Overfull' main.log | head -5 || true
  echo "OK -> $DIR/main.pdf"
else
  echo "Build lỗi. Trích log:"
  grep -hE '^error|^!|^l\.[0-9]+' build.out main.log 2>/dev/null | head -30 || tail -30 build.out
  cp build.out "$DIR/build-error.log"
  echo "Log đầy đủ: $DIR/build-error.log"
  exit 1
fi
