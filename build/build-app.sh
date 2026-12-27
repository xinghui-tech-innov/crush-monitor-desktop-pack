#!/bin/bash
# 构建 CrushMonitor.app（macOS）
#
# 产物：dist/CrushMonitor.app
# 可调环境变量：
#   VERSION       写入 Info.plist 的版本号（默认 1.4.0）
#   SRC           上游源码目录（默认 ./upstream，不存在会自动从 GitHub 下载）
#   NODE_BIN      指定 node 二进制（默认按 uname -m 从 nodejs.org 下载）
#   NODE_VERSION  下载的 node 版本（默认 22.22.2）
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"

VERSION="${VERSION:-1.4.0}"
UPSTREAM_REPO="${UPSTREAM_REPO:-FerryCorleone/crush-monitor}"
UPSTREAM_REF="${UPSTREAM_REF:-main}"
SRC="${SRC:-$ROOT/upstream}"
APP="$ROOT/dist/CrushMonitor.app"
NODE_VERSION="${NODE_VERSION:-22.22.2}"
NODE_BIN="${NODE_BIN:-}"

for c in curl npm node swiftc sips iconutil; do
  command -v "$c" >/dev/null || { echo "缺少命令: $c"; exit 1; }
done

echo "==> 1/6 准备上游源码"
if [ ! -f "$SRC/package.json" ]; then
  mkdir -p "$SRC"
  curl -fsSL "https://codeload.github.com/$UPSTREAM_REPO/tar.gz/refs/heads/$UPSTREAM_REF" \
    | tar xz -C "$SRC" --strip-components=1
fi

if [ -f "$HERE/parser-slash-date.patch" ]; then
  # -N：已打过的补丁直接跳过，不弹交互式提问（否则会卡住等 stdin）
  if patch -p1 -N --dry-run -s -d "$SRC" < "$HERE/parser-slash-date.patch" >/dev/null 2>&1; then
    patch -p1 -N -s -d "$SRC" < "$HERE/parser-slash-date.patch"
    echo "    已应用斜杠日期补丁"
  fi
fi

echo "==> 2/6 安装上游依赖并构建前端"
cd "$SRC"
[ -d node_modules ] || npm ci
npm run build

echo "==> 3/6 组装 .app 骨架"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/app"
# 原生 WKWebView 宿主：真正的窗口应用，不再开浏览器
swiftc -O -swift-version 5 "$HERE/host-macos.swift" \
  -o "$APP/Contents/MacOS/CrushMonitor" -framework Cocoa -framework WebKit
chmod +x "$APP/Contents/MacOS/CrushMonitor"
sed "s/__VERSION__/$VERSION/g" "$HERE/Info.plist" > "$APP/Contents/Info.plist"

cp -R "$SRC/dist" "$SRC/server" "$SRC/shared" "$APP/Contents/Resources/app/"

echo "==> 4/6 安装运行时依赖（最小集合）"
cd "$APP/Contents/Resources/app"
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

echo "==> 5/6 放入 node 二进制 + 图标"
if [ -n "$NODE_BIN" ]; then
  cp "$NODE_BIN" "$APP/Contents/Resources/node"
else
  TMPD="$(mktemp -d)"
  case "$(uname -m)" in
    x86_64) NODE_ARCH=x64 ;;
    arm64)  NODE_ARCH=arm64 ;;
    *) echo "不支持的架构: $(uname -m)"; exit 1 ;;
  esac
  curl -fsSL "https://nodejs.org/dist/v$NODE_VERSION/node-v$NODE_VERSION-darwin-$NODE_ARCH.tar.gz" \
    | tar xz -C "$TMPD" --strip-components=1
  cp "$TMPD/bin/node" "$APP/Contents/Resources/node"
  rm -rf "$TMPD"
fi
chmod +x "$APP/Contents/Resources/node"

if [ -f "$HERE/icon.icns" ]; then
  cp "$HERE/icon.icns" "$APP/Contents/Resources/icon.icns"
else
  bash "$HERE/make-icon.sh" "$APP/Contents/Resources/icon.icns"
fi

echo "==> 6/6 ad-hoc 签名"
codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || echo "    (签名跳过，不影响本地运行)"

echo "完成: $APP"
du -sh "$APP"
