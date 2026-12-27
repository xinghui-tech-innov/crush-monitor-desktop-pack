#!/bin/bash
# CrushMonitor.app 启动器
# 干的事：找到包里的 node → 起本地服务 → 自动打开浏览器
set -euo pipefail

HERE="$(cd "$(dirname "$0")/.." && pwd)"
RES="$HERE/Resources"
APP="$RES/app"
NODE="$RES/node"
PORT="${PORT:-3178}"
URL="http://127.0.0.1:${PORT}/"

fail() {
  osascript -e "display dialog \"$1\" buttons {\"好\"} default button 1 with title \"好感监控器\"" >/dev/null 2>&1 || true
  exit 1
}

# 已经有实例在跑 → 直接打开页面，不重复启动
if curl -fsS --max-time 2 "http://127.0.0.1:${PORT}/api/health" >/dev/null 2>&1; then
  open "$URL"
  exit 0
fi

[ -x "$NODE" ] || fail "包里的 node 找不到或没有执行权限：$NODE"
[ -d "$APP" ] || fail "包里的 app 目录缺失：$APP"

# 配置（模型 / Key）放用户目录，不写进 .app，升级覆盖也不会丢
DATA="$HOME/Library/Application Support/CrushMonitor"
mkdir -p "$DATA"
export CRUSH_CONFIG_PATH="$DATA/model.json"

cd "$APP"
export CRUSH_OPEN_BROWSER=1
export PORT

exec "$NODE" node_modules/tsx/dist/cli.mjs server/index.ts
