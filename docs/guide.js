(() => {
  const I18N = {
    en: {
      navPreview: "Preview",
      navGuide: "Guide",
      navFeatures: "Features",
      navChangelog: "Changelog",
      guideEyebrow: "DOCUMENTATION & GUIDANCE",
      guideTitle: "How to use BuildBeacon",
      guideSub:
        "Everything you need to go from download to live Xcode Cloud monitoring and reactive coding-agent notifications in under two minutes.",
      tocTitle: "On this page",
      toc1: "01 · Install & Display Modes",
      toc2: "02 · App Store Connect API",
      toc3: "03 · GitHub CLI Mode",
      toc4: "04 · Daily Workflow",
      toc5: "05 · Coding-Agent CLI",
      toc6: "06 · Privacy & FAQ",
      s1Title: "Install & Choose Your Display Mode",
      s1Intro:
        "Download the prebuilt macOS archive from GitHub Releases (macOS 15+, Apple Silicon arm64 prebuilt; Intel Macs can build from source below), unzip it, and move BuildBeacon.app into /Applications.",
      s1L1: "Open BuildBeacon. Prebuilt open-source releases are ad-hoc signed (not notarized yet), so on first launch after a browser download, Right-Click → Open (or run xattr -cr /Applications/BuildBeacon.app). By default it runs in Dock Only mode so your menu bar stays uncluttered.",
      s1L2: "Open Settings (⌘,) › General anytime to switch between Dock Only, Dock & Menu Bar, or Menu Bar Only, and enable Launch at Login.",
      s1L3: "Future releases are delivered automatically via Ed25519-signed Sparkle 2 updates (BuildBeacon › Check for Updates…).",
      s1BuildLocal: "Prefer building from source (macOS app + buildbeacon CLI)?",
      s2Title: "Connect App Store Connect API (All Team Projects)",
      s2Intro:
        "A single read-only App Store Connect API key automatically discovers every Xcode Cloud product across your Apple Developer team.",
      s2L1: "Sign in to App Store Connect and go to Users and Access › Integrations › App Store Connect API.",
      s2L2: "Click Generate API Key, name it BuildBeacon Read-Only, and assign the Developer role.",
      s2L3: "Download the AuthKey_XXXXXXXXXX.p8 file (Apple lets you download it once) and copy the Issuer ID and Key ID.",
      s2L4: "In BuildBeacon, open Settings (⌘,) › ASC API, paste your Issuer ID & Key ID, and drop or select the .p8 file.",
      s2L5: "Click Save & Test Connection. Your discovered Xcode Cloud projects will appear immediately under Discovered Projects.",
      s2Callout:
        "Your private .p8 key is stored exclusively inside macOS Keychain. BuildBeacon signs short-lived ES256 JWTs locally using Apple CryptoKit and talks directly to api.appstoreconnect.apple.com.",
      s3Title: "Zero-Config GitHub CLI Fallback",
      s3Intro:
        "Don't want to create an App Store Connect key yet? BuildBeacon can read Xcode Cloud check-runs and queued check-suites through your local authenticated gh CLI.",
      s3L1: "Enable GitHub CLI Mode in Settings › General and point it at your local workspace folder (e.g. ~/Coding).",
      s3L2: "BuildBeacon scans git remotes locally and queries GitHub check-runs/check-suites for active Xcode Cloud builds.",
      s4Title: "Daily Workflow & Keyboard Shortcuts",
      s4Intro:
        "BuildBeacon is built for glanceability: check the Dock icon from the corner of your eye, and open the window only when you want details.",
      s4L1: "Live Dock Icon: Spinning blue ring + number = active builds; emerald ✓ = all latest builds passed; coral ✕ = a project needs attention.",
      s4L2: "Drill into History: Click any project header row to open its full Xcode Cloud Run History with success rate, average duration, 14-run health strip, and workflow filters.",
      s4L3: "Jump to Logs: Click any build row in the overview or history table to open the exact Xcode Cloud build log in your browser.",
      kb1: "Search projects & workflows",
      kb2: "Refresh build status now",
      kb3: "Open Main Window",
      kb4: "Open Settings",
      s5Title: "Wake Up Your Coding Agent Automatically",
      s5Intro:
        "BuildBeacon writes live state to ~/.buildbeacon/state.json and ships a companion CLI (buildbeacon) so AI coding agents never waste tokens polling or touch your API keys.",
      s5Note:
        "While an agent is waiting, BuildBeacon tags that exact build row with a subtle ✦ Agent pill so you can see which agent is watching which commit.",
      s6Title: "Privacy, Security & FAQ",
      s6L1: "Does BuildBeacon send any analytics or use a proxy server? No. Every request goes straight from your Mac to Apple or GitHub. Zero telemetry.",
      s6L2: "Why does macOS Gatekeeper warn on first launch or ask for Keychain access after an update? Open-source GitHub Releases are currently ad-hoc signed (not Developer ID notarized; Sparkle updates are verified with Ed25519). On first launch after downloading via browser, Right-Click → Open or run xattr -cr /Applications/BuildBeacon.app. After replacing an ad-hoc binary, macOS may ask once to confirm Keychain access.",
      s6L3: "My project isn't showing up under ASC API. Open Settings › ASC API and check Discovered Projects. Ensure the API key has at least the Developer role and that the app has at least one Xcode Cloud workflow configured.",
      footerNote: "Independent open-source project. Not affiliated with Apple Inc.",
      footerHome: "← Back to Overview"
    },
    zh: {
      navPreview: "交互预览",
      navGuide: "使用指南",
      navFeatures: "核心特性",
      navChangelog: "更新记录",
      guideEyebrow: "使用文档与上手指南",
      guideTitle: "BuildBeacon 使用指南",
      guideSub:
        "两分钟完成安装、配置 App Store Connect API 或 GitHub CLI，以及接入 Coding Agent 响应式唤醒。",
      tocTitle: "本页目录",
      toc1: "01 · 安装与显示模式",
      toc2: "02 · 配置 ASC API 密钥",
      toc3: "03 · GitHub CLI 零配置",
      toc4: "04 · 日常使用与快捷键",
      toc5: "05 · Coding Agent 接入",
      toc6: "06 · 隐私与常见问题",
      s1Title: "安装与选择显示模式",
      s1Intro:
        "前往 GitHub Releases 下载最新 macOS 压缩包（macOS 15+，预编译版为 Apple Silicon arm64；Intel Mac 可按下方命令本地编译），解压后将 BuildBeacon.app 拖入 /Applications。",
      s1L1: "打开 BuildBeacon。开源直发版本当前采用 ad-hoc 签名（暂未走 Apple 公证），首次从浏览器下载打开时可右键 → 打开（或执行 xattr -cr /Applications/BuildBeacon.app）。默认采用「仅 Dock」模式，不会占用菜单栏空间。",
      s1L2: "随时可在 设置 (⌘,) › General 中切换「仅 Dock」「Dock + 菜单栏」或「仅菜单栏」，并开启「开机自启动」。",
      s1L3: "后续版本通过 Ed25519 签名的 Sparkle 2 自动推送更新（菜单栏 BuildBeacon › Check for Updates…）。",
      s1BuildLocal: "如果你想从源码一键编译安装（同时安装 macOS App 与 buildbeacon CLI）：",
      s2Title: "连接 App Store Connect API（推荐，覆盖团队全部项目）",
      s2Intro:
        "只需一把只读 App Store Connect API 密钥，即可自动发现你 Apple 开发者团队下所有配置了 Xcode Cloud 的项目。",
      s2L1: "登录 App Store Connect，进入「用户和访问 › 集成 › App Store Connect API」。",
      s2L2: "点击「生成 API 密钥」，命名为 BuildBeacon Read-Only，角色选择「Developer（开发者）」即可。",
      s2L3: "下载 AuthKey_XXXXXXXXXX.p8 文件（Apple 仅允许下载一次），并复制页面的 Issuer ID 与 Key ID。",
      s2L4: "打开 BuildBeacon 设置 (⌘,) › ASC API，填入 Issuer ID 和 Key ID，拖入或选择刚才的 .p8 文件。",
      s2L5: "点击「Save & Test Connection」，下方「Discovered Projects」会立刻列出密钥覆盖的所有 Xcode Cloud 项目。",
      s2Callout:
        "你的 .p8 私钥仅保存在本机 macOS 钥匙串（Keychain）中。BuildBeacon 使用 Apple CryptoKit 在本地签发短时效 ES256 JWT，直连 api.appstoreconnect.apple.com。",
      s3Title: "零配置 GitHub CLI 模式",
      s3Intro:
        "暂时不想建 ASC 密钥？只要本机已经登录 gh CLI，BuildBeacon 就能直接读取 GitHub check-runs 与排队中的 check-suites。",
      s3L1: "在 设置 › General 中开启 GitHub CLI 模式，并指定你的本地代码根目录（例如 ~/Coding）。",
      s3L2: "BuildBeacon 会在本地扫描 git remote 并查询对应仓库的 Xcode Cloud 构建状态。",
      s4Title: "日常使用与快捷键",
      s4Intro:
        "BuildBeacon 的设计目标是「扫一眼就有数」：平时只看 Dock 图标，想查详情再点开窗口。",
      s4L1: "动态 Dock 图标：蓝色旋转环 + 数字 = 正在构建的数量；绿色 ✓ = 所有项目最新构建均通过；红色 ✕ = 有项目失败需要处理。",
      s4L2: "钻取构建历史：点击任意项目标题行，进入该项目的完整 Xcode Cloud 历史页（成功率、平均耗时、最近 14 次健康柱状条与工作流筛选）。",
      s4L3: "一键跳日志：点击总览或历史里的任意构建行，直接在浏览器打开对应的 Xcode Cloud 日志页。",
      kb1: "搜索项目与工作流",
      kb2: "立即刷新构建状态",
      kb3: "打开主窗口",
      kb4: "打开设置",
      s5Title: "自动唤醒你的 Coding Agent",
      s5Intro:
        "BuildBeacon 会把实时状态同步到 ~/.buildbeacon/state.json，并提供配套命令行工具 buildbeacon，让 AI Coding Agent 无需反复轮询，也无需接触你的 API 密钥。",
      s5Note:
        "当某个 Agent 正在等待某个 commit 的构建时，BuildBeacon 会在对应构建行贴上柔和的 ✦ Agent 徽标，方便你一眼知道谁在盯哪个任务。",
      s6Title: "隐私、安全与常见问题",
      s6L1: "BuildBeacon 会收集统计数据或经过第三方中转服务器吗？完全不会。所有请求均由你的 Mac 直连 Apple 或 GitHub，零埋点。",
      s6L2: "为什么首次打开会提示 Gatekeeper，或更新后再次询问钥匙串授权？当前开源 Releases 采用 ad-hoc 签名（Sparkle 自动更新由 Ed25519 签名校验）。浏览器首次下载后可右键 → 打开或运行 xattr -cr /Applications/BuildBeacon.app；替换 ad-hoc 二进制后 macOS 可能会再次确认一次钥匙串访问授权。",
      s6L3: "ASC API 连上了但看不到某个项目？请在 设置 › ASC API 查看「Discovered Projects」列表，确认密钥具备 Developer 角色且该项目至少配置了一个 Xcode Cloud Workflow。",
      footerNote: "独立开源项目，与 Apple Inc. 无关。",
      footerHome: "← 返回首页"
    }
  };

  const $langBtn = document.getElementById("langToggle");
  const $themeBtn = document.getElementById("themeToggle");

  function applyLang(lang) {
    const dict = I18N[lang] || I18N.en;
    document.documentElement.lang = lang === "zh" ? "zh-CN" : "en";
    document.querySelectorAll("[data-i18n]").forEach((el) => {
      const key = el.dataset.i18n;
      if (dict[key]) el.textContent = dict[key];
    });
    if ($langBtn) $langBtn.textContent = lang === "zh" ? "EN" : "中文";
    localStorage.setItem("bb_lang", lang);
  }

  function applyTheme(theme) {
    document.documentElement.dataset.theme = theme;
    if ($themeBtn) $themeBtn.textContent = theme === "dark" ? "☀︎" : "☾";
    localStorage.setItem("bb_theme", theme);
  }

  $langBtn?.addEventListener("click", () => {
    const next = localStorage.getItem("bb_lang") === "zh" ? "en" : "zh";
    applyLang(next);
  });

  $themeBtn?.addEventListener("click", () => {
    const next = document.documentElement.dataset.theme === "dark" ? "light" : "dark";
    applyTheme(next);
  });

  document.querySelectorAll(".copy-btn").forEach((btn) => {
    btn.addEventListener("click", async () => {
      const text = btn.dataset.copy || "";
      try {
        await navigator.clipboard.writeText(text);
        const orig = btn.textContent;
        btn.textContent = "Copied";
        setTimeout(() => {
          btn.textContent = orig;
        }, 1400);
      } catch {}
    });
  });

  applyTheme(localStorage.getItem("bb_theme") || "dark");
  applyLang(localStorage.getItem("bb_lang") || "en");
})();
