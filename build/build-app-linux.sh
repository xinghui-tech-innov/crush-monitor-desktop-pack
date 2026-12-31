#!/bin/bash
# 构建 CrushMonitor（Linux 目录，打 tar.gz 用）
#
# 产物：dist/CrushMonitor/
# 可调环境变量：VERSION / SRC / NODE_BIN / NODE_VERSION
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"

VERSION="${VERSION:-1.4.0}"
UPSTREAM_REPO="${UPSTREAM_REPO:-FerryCorleone/crush-monitor}"
UPSTREAM_REF="${UPSTREAM_REF:-main}"
SRC="${SRC:-$ROOT/upstream}"
OUT="$ROOT/dist/CrushMonitor"
NODE_VERSION="${NODE_VERSION:-22.22.2}"
NODE_BIN="${NODE_BIN:-}"

for c in curl npm node tar; do
  command -v "$c" >/dev/null || { echo "缺少命令: $c"; exit 1; }
done

echo "==> 1/6 准备上游源码"
if [ ! -f "$SRC/package.json" ]; then
  mkdir -p "$SRC"
  curl -fsSL "https://codeload.github.com/$UPSTREAM_REPO/tar.gz/refs/heads/$UPSTREAM_REF" \
    | tar xz -C "$SRC" --strip-components=1
fi

if [ -f "$HERE/parser-slash-date.patch" ]; then
  if patch -p1 -N --dry-run -s -d "$SRC" < "$HERE/parser-slash-date.patch" >/dev/null 2>&1; then
    patch -p1 -N -s -d "$SRC" < "$HERE/parser-slash-date.patch"
    echo "    已应用斜杠日期补丁"
  fi
fi

echo "==> 2/6 安装上游依赖并构建前端"
cd "$SRC"
[ -d node_modules ] || npm ci
npm run build

echo "==> 3/6 组装目录"
rm -rf "$OUT"
mkdir -p "$OUT/app"
cp -R "$SRC/dist" "$SRC/server" "$SRC/shared" "$OUT/app/"

echo "==> 3.5/6 编译 GTK 宿主（原生窗口）"
command -v gcc >/dev/null || { echo "缺少 gcc"; exit 1; }
command -v pkg-config >/dev/null || { echo "缺少 pkg-config"; exit 1; }
if pkg-config --exists webkit2gtk-4.1; then
  WEBKIT_PKG=webkit2gtk-4.1
elif pkg-config --exists webkit2gtk-4.0; then
  WEBKIT_PKG=webkit2gtk-4.0
else
  echo "缺少 webkit2gtk 开发包（libwebkit2gtk-4.1-dev 或 libwebkit2gtk-4.0-dev）"; exit 1
fi
gcc -O2 -o "$OUT/CrushMonitor" "$HERE/host-linux.c" \
  $(pkg-config --cflags --libs gtk+-3.0 "$WEBKIT_PKG")
chmod +x "$OUT/CrushMonitor"

echo "==> 4/6 安装运行时依赖（最小集合）"
cd "$OUT/app"
cat > package.json <<'EOF'
{
  "name": "crush-monitor-app",
  "private": true,
  "type": "module",
  "dependencies": {
    "@typesafe-ai/sdk": "^0.6.0",
    "dotenv": "^16.4.0",
    "express": "^5.1.0",
    "tsx": "^4.19.0",
    "zod": "^3.24.0"
  }
}
EOF
rm -f package-lock.json
npm install --no-audit --no-fund

echo "==> 5/6 放入 node 二进制"
if [ -n "$NODE_BIN" ]; then
  cp "$NODE_BIN" "$OUT/node"
else
  TMPD="$(mktemp -d)"
  curl -fsSL "https://nodejs.org/dist/v$NODE_VERSION/node-v$NODE_VERSION-linux-x64.tar.xz" \
    | tar xJ -C "$TMPD" --strip-components=1
  cp "$TMPD/bin/node" "$OUT/node"
  rm -rf "$TMPD"
fi
chmod +x "$OUT/node"

echo "==> 6/6 完成"
echo "完成: $OUT"
du -sh "$OUT"
