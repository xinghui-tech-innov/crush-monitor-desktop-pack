# 构建 CrushMonitor（Windows 目录，打 zip 用）
# 产物：dist\CrushMonitor\
# 可调环境变量：VERSION / SRC / NODE_VERSION
$ErrorActionPreference = "Stop"

$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
$Root = Split-Path -Parent $Here

$Version = if ($env:VERSION) { $env:VERSION } else { "1.4.0" }
$UpstreamRepo = if ($env:UPSTREAM_REPO) { $env:UPSTREAM_REPO } else { "FerryCorleone/crush-monitor" }
$UpstreamRef = if ($env:UPSTREAM_REF) { $env:UPSTREAM_REF } else { "main" }
$Src = if ($env:SRC) { $env:SRC } else { Join-Path $Root "upstream" }
$NodeVersion = if ($env:NODE_VERSION) { $env:NODE_VERSION } else { "22.22.2" }
$Out = Join-Path $Root "dist\CrushMonitor"

Write-Host "==> 1/6 准备上游源码"
if (-not (Test-Path (Join-Path $Src "package.json"))) {
  New-Item -ItemType Directory -Force -Path $Src | Out-Null
  $tgz = Join-Path $env:TEMP "crush-upstream.tar.gz"
  curl.exe -fsSL -o $tgz "https://codeload.github.com/$UpstreamRepo/tar.gz/refs/heads/$UpstreamRef"
  tar.exe -xzf $tgz -C $Src --strip-components=1
}

node (Join-Path $Here "apply-patch.mjs") (Join-Path $Src "shared\parser.ts")

Write-Host "==> 2/6 安装上游依赖并构建前端"
Push-Location $Src
try {
  if (-not (Test-Path "node_modules")) { npm ci }
  npm run build
} finally { Pop-Location }

Write-Host "==> 3/6 组装目录"
if (Test-Path $Out) { Remove-Item -Recurse -Force $Out }
New-Item -ItemType Directory -Force -Path (Join-Path $Out "app") | Out-Null
Copy-Item (Join-Path $Src "dist")   (Join-Path $Out "app\dist")   -Recurse
Copy-Item (Join-Path $Src "server") (Join-Path $Out "app\server") -Recurse
Copy-Item (Join-Path $Src "shared") (Join-Path $Out "app\shared") -Recurse

Write-Host "==> 3.5/6 下载 WebView2 SDK 并编译原生窗口宿主"
$wvVer = "1.0.3240.44"
$wvZip = Join-Path $env:TEMP "webview2-sdk.zip"
$wvDir = Join-Path $env:TEMP "webview2-sdk"
if (-not (Test-Path $wvZip)) {
  curl.exe -fsSL -o $wvZip "https://api.nuget.org/v3-flatcontainer/microsoft.web.webview2/$wvVer/microsoft.web.webview2.$wvVer.nupkg"
}
if (Test-Path $wvDir) { Remove-Item -Recurse -Force $wvDir }
Expand-Archive -Path $wvZip -DestinationPath $wvDir -Force

Copy-Item (Join-Path $wvDir "lib\net462\Microsoft.Web.WebView2.Core.dll") $Out
Copy-Item (Join-Path $wvDir "lib\net462\Microsoft.Web.WebView2.WinForms.dll") $Out
Copy-Item (Join-Path $wvDir "build\native\x64\WebView2Loader.dll") $Out

$csc = Join-Path $env:WINDIR "Microsoft.NET\Framework64\v4.0.30319\csc.exe"
$cscArgs = @(
  "/nologo",
  "/target:winexe",
  "/platform:x64",
  "/out:$Out\CrushMonitor.exe",
  "/r:System.dll",
  "/r:System.Drawing.dll",
  "/r:System.Windows.Forms.dll",
  "/r:$Out\Microsoft.Web.WebView2.Core.dll",
  "/r:$Out\Microsoft.Web.WebView2.WinForms.dll",
  (Join-Path $Here "host-windows.cs")
)
& $csc @cscArgs
if ($LASTEXITCODE -ne 0) { throw "csc 编译失败（exit $LASTEXITCODE）" }

Write-Host "==> 4/6 安装运行时依赖（最小集合）"
$appDir = Join-Path $Out "app"
$pkg = @'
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
'@
Set-Content -Path (Join-Path $appDir "package.json") -Value $pkg -Encoding ascii
Push-Location $appDir
try { npm install --no-audit --no-fund } finally { Pop-Location }

Write-Host "==> 5/6 放入 node.exe"
$zip = Join-Path $env:TEMP "node-win-x64.zip"
$nodeDir = Join-Path $env:TEMP "node-win-x64"
curl.exe -fsSL -o $zip "https://nodejs.org/dist/v$NodeVersion/node-v$NodeVersion-win-x64.zip"
if (Test-Path $nodeDir) { Remove-Item -Recurse -Force $nodeDir }
Expand-Archive -Path $zip -DestinationPath $nodeDir -Force
Copy-Item (Join-Path $nodeDir "node-v$NodeVersion-win-x64\node.exe") (Join-Path $Out "node.exe")

Write-Host "==> 6/6 完成"
Write-Host "完成: $Out"
Get-ChildItem $Out | Select-Object Name, Length
