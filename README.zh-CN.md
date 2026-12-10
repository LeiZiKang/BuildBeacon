<p align="left">
  <img src="docs/assets/app-icon.png" width="84" height="84" alt="BuildBeacon App Icon" />
</p>

# BuildBeacon

[English](README.md) | [简体中文](README.zh-CN.md) · [在线官网](https://leizikang.github.io/BuildBeacon/) · [更新日志](CHANGELOG.md)

**原生、100% 本机运行的 macOS Xcode Cloud 多项目主窗口与菜单栏监控仪。**

> **在线交互演示与官网：** https://leizikang.github.io/BuildBeacon/

---

## 核心特性

- **完整 Main Window 与三种显示模式**：支持 **仅 Dock（Dock Only）** 完全隐藏菜单栏图标、给拥挤的 macOS 菜单栏留出空间（同时在 Dock 图标显示实时构建角标），也可随时在工具栏或 **设置 → General** 切换 **Dock & 菜单栏** 或 **仅菜单栏**。
- **项目卡片专属 App Icon**：每个项目块自动从已安装 App、Xcode DerivedData 产物、本地 `AppIcon.appiconset` 或 App Store Connect `iconAssetToken` 解析真实图标，未命中时提供圆角字母兜底。
- **实时项目搜索（`⌘F`）**：主窗口原生工具栏搜索与菜单栏弹窗搜索，支持按项目名、Workflow、分支、Commit SHA、提交说明或正在盯盘的 Agent 标签即时筛选。
- **ASC 只读 Key 或零配置 `gh` CLI**：一把只读 Key 覆盖全团队项目，也支持直接复用本机已登录的 `gh` CLI 开箱即用。
- **精准唤醒 AI Agent（`buildbeacon` CLI + Hooks）**：构建完成或失败瞬间自动唤醒负责该 commit 的对应 Agent，0 Token 轮询消耗，且 Agent 全程接触不到 `.p8` 私钥。
- **本地 + 公开仓库一体化 CI/CD**：一条命令同步更新本机 `/Applications/BuildBeacon.app`、`~/.local/bin/buildbeacon`、GitHub Releases 与 GitHub Pages 官网。

---

## 架构总览

```mermaid
flowchart LR
    ASC["App Store Connect API<br/>(Keychain .p8 · ES256)"] --> Core["BuildBeaconCore<br/>(轮询 · 搜索 · EventBus)"]
    GH["本机 gh CLI<br/>(零配置 Check Runs)"] --> Core
    Icons["本地 App / DerivedData<br/>/ ASC Icon Token"] --> UI["BuildBeacon.app (macOS 15+)<br/>主窗口 · Dock 角标 · 可选菜单栏"]
    Core --> UI
    Core --> Bus["~/.buildbeacon/<br/>state.json · events.jsonl · watches.json"]
    Bus --> CLI["buildbeacon wait / watch<br/>(零 Token 唤醒 Agent)"]
```

---

## 快速开始

### 下载或本地一键安装
直接从 **[GitHub Releases](https://github.com/LeiZiKang/BuildBeacon/releases/latest)** 下载预编译版本，或本地克隆后一键编译安装到 `/Applications/BuildBeacon.app` 与 `~/.local/bin/buildbeacon`：
```bash
git clone https://github.com/LeiZiKang/BuildBeacon.git
cd BuildBeacon
./scripts/ship.sh --local-only
```
也可以打开 `BuildBeacon.xcworkspace`，在 Xcode 中选中 **`BuildBeacon`** scheme 按 `⌘R` 运行（需要 macOS 15.0+）。

### 一键同步更新本地 + Public（CI/CD）
```bash
./scripts/ship.sh 0.3.0          # 升版本号 + 单测 + 重编安装本机 App 与 CLI + 刷新节奏图 + 推送 main 与 v0.3.0 tag
./scripts/ship.sh --local-only   # 仅更新本机 App 与 CLI
```
推送 `main` 与 `v*` tag 后，GitHub Actions 会自动执行：
1. **CI**（`.github/workflows/ci.yml`）：`swift test` + Release CLI + XcodeGen + macOS App 构建验证；
2. **Release**（`.github/workflows/release.yml`）：自动打包上传 `BuildBeacon-vX.Y.Z-macOS.zip` 与 `SHA256SUMS.txt`；
3. **Pages**（`.github/workflows/pages.yml`）：自动更新 `https://leizikang.github.io/BuildBeacon/`。

---

## 更新日志与节奏

完整变更记录见 [CHANGELOG.md](CHANGELOG.md)。

![BuildBeacon Update Cadence](./assets/changelog-activity.svg)

---

## 开源协议

MIT License — 详见 [LICENSE](LICENSE)。

*BuildBeacon 为独立开源项目，与 Apple Inc. 无关。*
