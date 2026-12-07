#!/bin/zsh
# 构建并打包为可上传到 GitHub Releases 的 zip
set -e
cd "$(dirname "$0")"
VERSION="${1:-0.1.0}"
./build.sh
ARCH="$(uname -m)"
OUT="PetPal-v${VERSION}-macOS-${ARCH}.zip"
rm -f "$OUT"
ditto -c -k --keepParent build/PetPal.app "$OUT"
echo "📦 已生成: $(pwd)/$OUT"
