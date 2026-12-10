<p align="left">
  <img src="docs/assets/app-icon.png" width="84" height="84" alt="BuildBeacon App Icon" />
</p>

# BuildBeacon

[English](README.md) | [简体中文](README.zh-CN.md)

**原生、100% 本机运行的 macOS Xcode Cloud 多项目菜单栏监控与副屏仪表盘。**

一眼看清你 Apple Developer 团队下**所有 App** 当前有几个 Xcode Cloud 正在构建、排队或失败——不用在 App Store Connect 网页端逐个项目切换。

> **在线交互演示页：** https://leizikang.github.io/BuildBeacon/

---

## 为什么做 BuildBeacon？

当你同时维护多个 iOS / watchOS / macOS 项目时，盯 Xcode Cloud 构建非常折腾：
- App Store Connect 网页端只能一次看一个 App，且经常掉登录；
- Xcode 的 Report Navigator 只显示当前打开的那一个工程。

**BuildBeacon** 用一个极简原生 SwiftUI 应用解决这个问题：
- **完整 Main Window 与三种显示模式**：支持 **仅 Dock（Dock Only）** 模式完全隐藏菜单栏图标、给拥挤的 macOS 菜单栏留出空间（同时在 Dock 图标角标显示实时构建数），也可随时在工具栏或 **设置 → General** 切换 **Dock & 菜单栏** 或 **仅菜单栏**。
- **菜单栏实时角标（可选）**：开启后随时抬头即可看到当前正在跑 / 排队中的总构建数。
- **主窗口 / 副屏 Wallboard 大屏**：自适应多列仪表盘窗口可直接作为主窗口使用或常驻副屏，关闭窗口后后台轮询与通知不中断，点击 Dock 图标或 `⌘1` 随时唤回。
- **一把只读 Key 自动覆盖全团队项目**：直连官方 `/v1/ciProducts` 与 `/buildRuns` 接口，私钥仅存本机 macOS Keychain。
- **零配置 GitHub CLI 模式**：不想马上建 API Key 也可以直接利用本机已登录的 `gh` CLI 扫描近期仓库的 Xcode Cloud Check Runs。
- **系统原生完成通知**：任意项目构建成功或失败立即弹窗通知，点一下直达构建日志。
- **精准唤醒 AI Agent（`buildbeacon` CLI + Agent Hooks）**：构建完成或失败时自动通知**负责该 commit 的对应 Agent**（通吃 Antigravity / Claude Code / Codex / 自定义 Webhook），0 Token 轮询消耗，且 Agent 全程接触不到你的 `.p8` 私钥。
- **零第三方依赖、零后端**：使用苹果原生 CryptoKit 本机签发 ES256 JWT，无中转服务器、无任何统计上报。

---

## 构建完成自动通知负责的 AI Agent

`BuildBeacon.app` 作为唯一轮询器独占 Keychain 里的 `.p8` 私钥，每次刷新原子写入脱敏快照 `~/.buildbeacon/state.json`，并在构建结束时追加事件到 `~/.buildbeacon/events.jsonl`：

1. **零 Token 后台等待唤醒（`buildbeacon wait`，通吃所有 Agent）**：
   ```bash
   cd Packages/BuildBeaconCore && swift build -c release
   buildbeacon wait --project "Kestrel Notes" --commit "$(git rev-parse --short HEAD)" --agent "Auth Fix Agent"
   ```
   Agent 推完代码把该命令放入后台任务即可退出当前回合；菜单栏/Wallboard 会实时展示「正在被该 Agent 盯盘」，构建完成瞬间输出结构化 JSON 并按结果返回退出码 `0`（成功）/ `1`（失败），自动唤醒对应 Agent。
2. **定向 Watch / 全局 Webhook & Shell Hook**：
   支持通过 `buildbeacon watch add --project ... --commit ... --webhook ...` 注册一次性回调，或在 **设置 → Agent Hooks** 配置全局 Webhook 与可选本地 Shell Hook；用 `buildbeacon simulate-complete` 可随时本地联调测试。

---

## 快速开始

### 环境要求
- macOS 15.0+
- Xcode 16+

### 本地构建运行
```bash
git clone https://github.com/LeiZiKang/BuildBeacon.git
cd BuildBeacon
open BuildBeacon.xcworkspace
```
在 Xcode 中选择 **`BuildBeacon`** scheme，按 `⌘R` 运行。

### 运行核心单元测试
```bash
cd Packages/BuildBeaconCore
swift test
```

---

## 配置数据源

1. **App Store Connect API（推荐，完整覆盖所有项目与手动构建）**
   - 打开 App Store Connect → **用户和访问** → **集成** → **App Store Connect API**；
   - 新建一把 **Developer** 权限的团队密钥并下载 `.p8` 文件；
   - 在 BuildBeacon **设置 → App Store Connect** 填入 Issuer ID、Key ID 并选择 `.p8` 文件，点击 **Test Connection** 与 **Save to Keychain**。
2. **GitHub CLI 模式（免配置）**
   - 确保本机 `gh auth status` 已登录，并在 **设置 → GitHub CLI** 保持开启即可。

---

## 开源协议

MIT License — 详见 [LICENSE](LICENSE)。

*BuildBeacon 为独立开源项目，与 Apple Inc. 无关。*
