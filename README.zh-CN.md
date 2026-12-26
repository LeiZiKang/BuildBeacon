<p align="left">
  <img src="docs/assets/app-icon.png" width="76" height="76" alt="BuildBeacon App Icon" />
</p>

# BuildBeacon

[English](README.md) | [简体中文](README.zh-CN.md) · [在线官网](https://leizikang.github.io/BuildBeacon/) · [使用指南](https://leizikang.github.io/BuildBeacon/guide.html) · [更新日志](CHANGELOG.md)

**在 macOS 上监控 Xcode Cloud 和按需启用的 GitHub Actions。免费，源码可查（MITNC-1.1）。**

> **在线交互预览：** https://leizikang.github.io/BuildBeacon/ · **完整上手指南：** https://leizikang.github.io/BuildBeacon/guide.html

<p align="center">
  <img src="./assets/preview-wallboard.png" width="680" alt="BuildBeacon Editorial 主窗口" />
</p>

---

## 核心特性

- **实时动态 Dock 图标与默认仅 Dock 模式**：默认仅驻留 Dock，彻底释放顶部菜单栏空间；构建运行中 Dock 图标显示旋转蓝环与并发数，完成后切为绿色 `✓` 或红色 `✕`（空闲零定时器开销）。随时可在设置中切换 **仅 Dock / Dock + 菜单栏 / 仅菜单栏**。
- **Editorial 单栏极简主窗口与窗口置顶固定**：参考 Linear / Things 3 的克制排版——黑白低饱和分段筛选、精准 `running · queued` 状态头、2px 左侧状态细条、自动解析各项目真实 App Icon、`⌘F` 秒级搜索，以及工具栏 **Pin 置顶按钮**（`⇧⌘P`）随时将窗口固定在所有窗口最上方。
- 在主窗口使用 **Filter by Project**，或在菜单栏点 **Projects**，可多选项目、按来源区分同名项目，再叠加搜索与状态筛选。标签数字表示当前快照中匹配的构建条数。筛选仅在本次会话内生效，不影响后台监测、通知或 CLI。
- 点击主窗口或项目历史中的构建行，打开 **Build Detail View**，跟踪实时作业和步骤，查看编译错误。构建失败时可用 **Copy for Agent** 复制诊断信息，点击 **Open** 在浏览器中查看构建。
- 在 **Settings › ASC API** 选择 App Store Connect `.p8` 密钥，依次点击 **Test Connection** 和 **Save to Keychain**。点击可选的 Xcode Cloud 月度预算条查看每日估算图，按 App Store Connect 实际用量校准。
- **GitHub Actions** 需在 **Settings › GitHub** 中按需开启。输入 `owner/repo` 添加仓库，或点击 **Scan Repos** 勾选。独立的 Xcode Cloud 备用选项通过 `gh repo list` 查找最近的仓库，再读取 GitHub Checks。两者都复用本机 `gh` 登录。
- **Sparkle 2 自动更新与开机自启动**：内置 Ed25519 签名的 Sparkle 2 自动检查（`appcast.xml`）与原生 `SMAppService` 开机自启动。
- **CLI 与 Agent Skill** 支持用 `buildbeacon wait` 等待两种来源的构建完成，用 `buildbeacon errors` 排查失败原因。
- **100% 本地可审计**：ES256 JWT 通过 Apple CryptoKit 本地签发、私钥仅存 macOS Keychain，无任何埋点或中转服务器。

<table>
  <tr>
    <td align="center" width="54%">
      <img src="./assets/preview-history.png" alt="项目构建历史" />
      <br /><sub><b>项目构建历史</b> · 成功率、14 次健康柱状条与工作流筛选</sub>
    </td>
    <td align="center" width="46%">
      <img src="./assets/preview-popover.png" alt="可选菜单栏弹窗" />
      <br /><sub><b>菜单栏弹窗</b> · 拖动底边即可调整高度</sub>
    </td>
  </tr>
</table>

---

## 架构总览

```mermaid
flowchart LR
    ASC["App Store Connect API<br/>(Keychain .p8 · ES256)"] --> Core["BuildBeaconCore<br/>(轮询 · 搜索 · EventBus)"]
    GH["本机 gh CLI<br/>按需启用 GitHub Actions · Xcode Cloud Checks 备用方式"] --> Core
    Icons["本地 App / DerivedData<br/>/ ASC Icon Token"] --> UI["BuildBeacon.app (macOS 15+)<br/>Editorial 主窗口 · 动态 Dock 图标 · 可选菜单栏"]
    Core --> UI
    Core --> Bus["~/.buildbeacon/<br/>state.json · events.jsonl · diagnostics/ · watches.json"]
    Bus --> CLI["buildbeacon<br/>status · errors · wait · watch"]
```

---

## 快速开始

安装步骤、App Store Connect 与 GitHub 设置、快捷键和常见问题请查看 **[在线使用指南](https://leizikang.github.io/BuildBeacon/guide.html)**。

### 下载或本地一键安装
直接从 **[GitHub Releases](https://github.com/LeiZiKang/BuildBeacon/releases/latest)** 下载经过 Apple Developer ID 签名与公证的通用版压缩包（macOS 15+，支持 Apple Silicon `arm64` 与 Intel `x86_64`），解压后拖入 `/Applications` 即可直接打开。

在 v0.6.5 中，`./scripts/ship.sh --local-only` 会在本地编译并安装 Release 版应用和 CLI，分别安装到 `/Applications/BuildBeacon.app` 和 `~/.local/bin/buildbeacon`。如使用 v0.6.4，需加上 `--release-app` 才会构建 Release 版应用。
```bash
git clone https://github.com/LeiZiKang/BuildBeacon.git
cd BuildBeacon
./scripts/ship.sh --local-only
```
也可以打开 `BuildBeacon.xcworkspace`，在 Xcode 中选中 **`BuildBeacon`** scheme 按 `⌘R` 运行（需要 macOS 15.0+）。

### 本地安装与发布（CI/CD）
发布时，`./scripts/ship.sh <version>` 会更新版本、测试、安装、刷新节奏图，并推送 `main` 与版本标签。仅在本机安装时使用 `./scripts/ship.sh --local-only`，不会发布。

推送 `main` 与 `v*` 标签会触发对应的 GitHub Actions 工作流。
1. **CI**（`.github/workflows/ci.yml`）在代码变更时运行核心测试、CLI 检查和 macOS 构建。
2. **Release**（`.github/workflows/release.yml`）复用已上传的发布包或构建应用与 CLI，校验发布包并发布 Sparkle 更新源 `docs/appcast.xml`。
3. **Pages**（`.github/workflows/pages.yml`）自动更新 `https://leizikang.github.io/BuildBeacon/`。

---

## 内置 Agent Skill（`skills/buildbeacon/SKILL.md`）

仓库内置开箱即用的跨 Agent Skill（[`skills/buildbeacon/SKILL.md`](skills/buildbeacon/SKILL.md)），让 **Claude Code、Codex、Antigravity / Gemini** 等编码 Agent 自动知道如何通过 `buildbeacon status --json` 查 Xcode Cloud 与 GitHub Actions 构建结果、用 `buildbeacon errors` 直接读取编译报错、失败测试或 Actions 失败 Job/Step 日志（无需打开网页）、或在推送代码后用后台 `buildbeacon wait` 零 token 等待构建完成（失败时直接附带错误诊断 JSON）：

```bash
# 通过 npx skills 一键安装（推荐）
npx skills add LeiZiKang/BuildBeacon --skill buildbeacon

# 或从本地克隆软链到各 Agent 的 skills 目录
ln -sfn "$(pwd)/skills/buildbeacon" ~/.claude/skills/buildbeacon
ln -sfn "$(pwd)/skills/buildbeacon" ~/.codex/skills/buildbeacon
```

---

## 安全模型与已知限制

### 安全与隐私
- **Apple Developer ID 签名与公证**：自 `v0.5.3` 起，官方 GitHub Releases 均开启 Hardened Runtime、经 Developer ID 签名并通过 Apple 官方公证与装订（staple），下载解压即可直接打开，无需绕过 Gatekeeper。
- **私钥仅存钥匙串**：App Store Connect `.p8` 私钥仅存放在本机 macOS Keychain，绝不会写入 `~/.buildbeacon/`。
- **本地签发、零中转**：ES256 JWT 由 Apple CryptoKit 在本机签发，所有请求直连 `api.appstoreconnect.apple.com` 或本机 `gh` CLI，无埋点、无统计、无第三方服务器。
- **Agent 权限隔离**：Coding Agent 仅读取无密钥的 `~/.buildbeacon/state.json` 与 `events.jsonl`，全程接触不到 `.p8` 私钥。
- Sparkle 2 安装前会用 `appcast.xml` 中的签名信息校验**更新包的 Ed25519 签名**。

### 已知限制
- **本地源码编译的钥匙串提示**：官方公证版通过 Sparkle 自动更新可平滑保留 macOS Keychain 信任；若通过 `./scripts/ship.sh --local-only` 在本地重编未签名版本，macOS 首次启动时会再次确认一次钥匙串访问授权。
- BuildBeacon **在应用沙盒外运行**，以便调用 `gh`、解析本机图标并写入 `~/.buildbeacon/`。Actions 只监控当前 `gh` 账号有权访问且已勾选的仓库。BuildBeacon 不保存 GitHub 令牌。

---

## 更新日志与节奏

完整变更记录见 [CHANGELOG.md](CHANGELOG.md)。

![BuildBeacon Update Cadence](./assets/changelog-activity.svg)

---

## 许可证

MIT + No Capture License (`MITNC-1.1`) — 详见 [LICENSE](LICENSE)。

*BuildBeacon 是独立的源码公开项目，与 Apple Inc. 无关。*
