# Crush 好感监控器 · 桌面打包（macOS / Windows / Linux）

> **第三方打包**。源码与版权属于原作者 [**FerryCorleone/crush-monitor**](https://github.com/FerryCorleone/crush-monitor)（MIT）。
> 本仓库只做打包层，不改分析逻辑。

把 crush-monitor 打成双击就能打开的 `CrushMonitor.app`（macOS），也提供 Windows / Linux 的免安装包：
**自带 Node 运行时，不用装 Node，也不用敲命令**。

## 下载

到 [Releases](../../releases) 下载对应平台的压缩包：

| 文件 | 平台 | 怎么用 |
| --- | --- | --- |
| `CrushMonitor-1.4.0-macOS-x64.tar.gz` | macOS · Intel | 解压 → 把 `CrushMonitor.app` 拖进「应用程序」→ 右键 → 打开 |
| `CrushMonitor-1.4.0-macOS-arm64.tar.gz` | macOS · Apple Silicon | 同上 |
| `CrushMonitor-1.4.0-windows-x64.zip` | Windows x64 | 解压 → 双击 `CrushMonitor.exe` |
| `CrushMonitor-1.4.0-linux-x64.tar.gz` | Linux x64 | 解压 → `./CrushMonitor/CrushMonitor` |

**macOS 首次打开**：在「应用程序」里**右键 → 打开 → 再点「打开」**（未签名应用的常规提示）。
如果还是被拦，终端执行一次：

```bash
xattr -dr com.apple.quarantine "/Applications/CrushMonitor.app"
```

**Windows**：解压后双击 `CrushMonitor.exe`（需要系统里有 WebView2 Runtime，Win11 自带）。
首次可能被 SmartScreen 拦（未签名），点「更多信息 → 仍要运行」。

**Linux**：解压后跑 `./CrushMonitor/CrushMonitor`（需要系统里有 GTK3 + WebKit2GTK 4.1，
主流桌面发行版一般都有；没有的话装 `libwebkit2gtk-4.1-0`）。

## 它做了什么

- 把 **Node 22.22.2**（约 110 MB）和精简后的运行时依赖（约 21 MB）一起打进包里
- **三平台都是原生窗口应用**：macOS 用 WKWebView，Windows 用 WebView2，Linux 用 WebKit2GTK
- 窗口里直接显示界面，不再弹浏览器标签页
- 双击 → 启动本地服务 `http://127.0.0.1:3178/` → 显示界面
- 已经在跑的话再点一次只会重新显示窗口，不会重复启动
- 关窗口即退出（会顺便把后台 node 服务停掉）
- 模型配置 / API Key 不写进程序目录，升级覆盖也不会丢：

| 平台 | 配置文件位置 |
| --- | --- |
| macOS | `~/Library/Application Support/CrushMonitor/model.json` |
| Windows | `%APPDATA%\CrushMonitor\model.json` |
| Linux | `~/.config/CrushMonitor/model.json` |

- 退出：关窗口即可（macOS 也可以 ⌘Q）

## 第一次用

打开后会弹出「模型设置」，选平台、粘贴自己的 API Key，点「检测连接并保存」。

可以选的平台（详见上游 README）：Jev（TypeSafe / OpenCode / OpenRouter / Vercel）、
StartLux、Liquid AI、OpenAI Decisions，以及 DeepSeek、通义千问、智谱、Kimi、豆包等 LLM。
**Key 需要自己准备**，本仓库不含任何 Key。

## 和上游的差别（只在打包层）

| 项 | 说明 |
| --- | --- |
| 平台包装 | `build/` 里的 Info.plist、启动器、图标、构建脚本 |
| 自带 Node | 从 nodejs.org 下载对应平台的 node 二进制 |
| 精简依赖 | 只装运行时需要的 5 个包（express / zod / @typesafe-ai/sdk / dotenv / tsx） |
| 配置路径 | 用 `CRUSH_CONFIG_PATH` 指到用户目录（见上表） |
| 解析补丁 | `build/parser-slash-date.patch`：让三行格式也认 `2026/11/29 11:55` 这种斜杠日期（英文版微信） |

上游源码逻辑未做其他修改。

## 自己构建

GitHub Actions 会自动跑（`.github/workflows/build.yml`）：push main 出 artifact，打 `v*` tag 自动发 Release。

本地构建（按平台选一个）：

```bash
bash build/build-app.sh            # macOS → dist/CrushMonitor.app
bash build/build-app-linux.sh      # Linux → dist/CrushMonitor/
pwsh build/build-app-windows.ps1   # Windows → dist/CrushMonitor/
```

脚本都会自动：下载上游源码 → 打补丁 → `npm ci` → `npm run build` → 组装目录 → 装运行时依赖 → 下载 node。

可调环境变量：

| 变量 | 默认 | 说明 |
| --- | --- | --- |
| `VERSION` | `1.4.0` | 版本号（写进 Info.plist） |
| `SRC` | `./upstream` | 上游源码目录，不存在会自动下载 |
| `NODE_BIN` | 自动下载 | 指定已有 node 二进制（仅 macOS / Linux 脚本） |
| `NODE_VERSION` | `22.22.2` | 自动下载的 node 版本 |

macOS 本地构建还需要 `python3` + Pillow（生成图标，`build/icon.icns` 已提交进仓库，缺失才会用到）、
`sips` / `iconutil`（系统自带）。

产物在 `dist/` 下。

## 已知限制

- **未做代码签名**（macOS ad-hoc 签名 / Windows 无签名），首次打开需要手动放行
- 服务只监听 `127.0.0.1:3178`，端口被占用时不会自动换端口
- Windows 只提供免安装 zip，没有安装器 / 快捷方式
- Windows 需要系统里有 **WebView2 Runtime**（Win11 自带）；Linux 需要 **GTK3 + WebKit2GTK 4.1**
- 分析结果由 AI 生成，仅供娱乐参考；使用时聊天内容会发给你选择的模型平台

## 许可

上游项目 [FerryCorleone/crush-monitor](https://github.com/FerryCorleone/crush-monitor)，MIT 许可。
本仓库按 MIT 许可分发打包产物，版权归原作者及贡献者所有，不含任何密钥或用户数据。
本项目与微信、腾讯、TypeSafe 均无隶属关系。
