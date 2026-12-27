#!/bin/bash
# CrushMonitor（Linux）启动器
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
APP="$HERE/app"
NODE="$HERE/node"
PORT="${PORT:-3178}"
URL="http://127.0.0.1:${PORT}/"

# 已经在跑 → 直接打开页面
if curl -fsS --max-time 2 "http://127.0.0.1:${PORT}/api/health" >/dev/null 2>&1; then
  xdg-open "$URL" >/dev/null 2>&1 || true
  exit 0
fi

[ -x "$NODE" ] || { echo "找不到可执行的 node：$NODE"; exit 1; }

# 配置放用户目录，不写进程序目录
export CRUSH_CONFIG_PATH="${XDG_CONFIG_HOME:-$HOME/.config}/CrushMonitor/model.json"
mkdir -p "$(dirname "$CRUSH_CONFIG_PATH")"

cd "$APP"
export CRUSH_OPEN_BROWSER=1
export PORT

exec "$NODE" node_modules/tsx/dist/cli.mjs server/index.ts
