# Crush 好感监控器 · macOS 应用包

> **第三方打包**。源码与版权属于原作者 [**FerryCorleone/crush-monitor**](https://github.com/FerryCorleone/crush-monitor)（MIT）。
> 本仓库只做打包层，不改分析逻辑。

把 crush-monitor 打成双击就能打开的 `CrushMonitor.app`：**自带 Node 运行时，不用装 Node，也不用敲命令**。

## 下载

到 [Releases](../../releases) 下载对应架构的压缩包，解压后把 `CrushMonitor.app` 拖进「应用程序」：

| 文件 | 架构 | 适用 |
| --- | --- | --- |
| `CrushMonitor-1.4.0-macOS-x64.tar.gz` | x86_64 | Intel Mac |
| `CrushMonitor-1.4.0-macOS-arm64.tar.gz` | arm64 | Apple Silicon |

**首次打开**：在「应用程序」里**右键 → 打开 → 再点「打开」**（未签名应用的常规提示）。
如果还是被拦，终端执行一次：

```bash
xattr -dr com.apple.quarantine "/Applications/CrushMonitor.app"
```

## 它做了什么

- 把 **Node 22.22.2**（约 110 MB）和精简后的运行时依赖（约 21 MB）一起打进 `.app`
- 双击 → 启动本地服务 `http://127.0.0.1:3178/` → 自动打开浏览器
- 已经在跑的话再点一次只会重新打开页面，不会重复启动
- 模型配置 / API Key 存在 **`~/Library/Application Support/CrushMonitor/model.json`**，不写进 `.app`，升级覆盖也不会丢
- 退出：Dock 图标右键 → 退出（或活动监视器结束进程）

## 第一次用

打开后会弹出「模型设置」，选平台、粘贴自己的 API Key，点「检测连接并保存」。

可以选的平台（详见上游 README）：Jev（TypeSafe / OpenCode / OpenRouter / Vercel）、
StartLux、Liquid AI、OpenAI Decisions，以及 DeepSeek、通义千问、智谱、Kimi、豆包等 LLM。
**Key 需要自己准备**，本仓库不含任何 Key。

## 和上游的差别（只在打包层）

| 项 | 说明 |
| --- | --- |
| `.app` 包装 | 新增 `build/`（Info.plist、启动器、图标、构建脚本） |
| 自带 Node | 从 nodejs.org 下载对应架构的 node 二进制 |
| 精简依赖 | 只装运行时需要的 5 个包（express / zod / @typesafe-ai/sdk / dotenv / tsx） |
| 配置路径 | 用 `CRUSH_CONFIG_PATH` 指到 `~/Library/Application Support/CrushMonitor/` |
| 解析补丁 | `build/parser-slash-date.patch`：让三行格式也认 `2026/11/29 11:55` 这种斜杠日期（英文版微信） |

上游源码逻辑未做其他修改。

## 自己构建

```bash
bash build/build-app.sh
```

脚本会自动：下载上游源码 → `npm ci` → `npm run build` → 组装 `.app` → 装运行时依赖 → 下载 node → 生成图标 → ad-hoc 签名。

可调环境变量：

| 变量 | 默认 | 说明 |
| --- | --- | --- |
| `VERSION` | `1.4.0` | 写进 Info.plist 的版本号 |
| `SRC` | `./upstream` | 上游源码目录，不存在会自动下载 |
| `NODE_BIN` | 自动下载 | 指定已有 node 二进制 |
| `NODE_VERSION` | `22.22.2` | 自动下载的 node 版本 |

依赖：macOS、Node 22.12+、`python3` + Pillow（生成图标）、`sips` / `iconutil`（系统自带）。

产物在 `dist/CrushMonitor.app`。

## 已知限制

- **未做代码签名**，首次打开需要右键 → 打开
- 服务只监听 `127.0.0.1:3178`，端口被占用时不会自动换端口
- 只打包 macOS（Windows 版请看 [RYANFFY/crush-monitor-pack](https://github.com/RYANFFY/crush-monitor-pack)）
- 分析结果由 AI 生成，仅供娱乐参考；使用时聊天内容会发给你选择的模型平台

## 许可

上游项目 [FerryCorleone/crush-monitor](https://github.com/FerryCorleone/crush-monitor)，MIT 许可。
本仓库按 MIT 许可分发打包产物，版权归原作者及贡献者所有，不含任何密钥或用户数据。
本项目与微信、腾讯、TypeSafe 均无隶属关系。
