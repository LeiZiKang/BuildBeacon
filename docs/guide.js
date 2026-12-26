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
        "Connect Xcode Cloud, opt into GitHub Actions, and investigate a failed build in the app or from your terminal.",
      tocTitle: "On this page",
      toc1: "01 · Install & Display Modes",
      toc2: "02 · App Store Connect API",
      toc3: "03 · GitHub CLI & Actions",
      toc4: "04 · Daily Workflow",
      toc5: "05 · Coding-Agent CLI",
      toc6: "06 · Privacy & FAQ",
      s1Title: "Install & Choose Your Display Mode",
      s1Intro:
        "Download the Apple-notarized Universal macOS archive from GitHub Releases (macOS 15+, Apple Silicon & Intel), unzip it, and move `BuildBeacon.app` into `/Applications`.",
      s1L1: "Open **BuildBeacon**. It starts in **Dock Only** mode by default.",
      s1L2: "In **Settings (⌘,) › General**, choose **Dock Only**, **Dock & Menu Bar**, or **Menu Bar Only**. You can also enable **Launch at Login**.",
      s1L3: "Choose **BuildBeacon › Check for Updates…** to check for Ed25519-signed updates through Sparkle 2.",
      s1BuildLocal: "To build and install the macOS app and `buildbeacon` CLI locally, run these commands.",
      s2Title: "Connect Xcode Cloud with App Store Connect",
      s2Intro:
        "BuildBeacon uses one App Store Connect API key to discover the Xcode Cloud projects your team can access.",
      s2L1: "Sign in to **App Store Connect** and go to **Users and Access › Integrations › App Store Connect API**.",
      s2L2: "Click **Generate API Key**, give the key a name such as `BuildBeacon`, and select the **Developer** role.",
      s2L3: "Download the `AuthKey_XXXXXXXXXX.p8` file (Apple lets you download it once) and copy the **Issuer ID** and **Key ID**.",
      s2L4: "In **Settings (⌘,) › ASC API**, enter both IDs and click **Choose .p8 File…** to select your private key.",
      s2L5: "Click **Test Connection**, then **Save to Keychain**. Check the list under **Discovered Projects**.",
      s2Budget: "For an estimate of monthly Xcode Cloud compute hours, enable **Show monthly compute budget strip** and set your plan and reset day. Click the strip to see daily usage and each project’s share. Choose **Calibrate** and enter the current cycle’s usage from App Store Connect.",
      s2Callout:
        "BuildBeacon keeps your `.p8` key in macOS Keychain. The **Keychain** status card shows the Key ID and a masked Issuer ID. The private key stays hidden.",
      s3Title: "GitHub CLI & GitHub Actions",
      s3Intro:
        "Check your local `gh` login, then open **Settings › GitHub**. The two options work independently. BuildBeacon stores no GitHub tokens.",
      s3L1: "Under **GitHub Actions CI/CD**, turn on **Monitor GitHub Actions Workflows**. Enter `owner/repo` and click **Add**, or click **Scan Repos** and select repositories from your `gh` account. Only selected repositories are monitored for Actions.",
      s3L2: "Turn on **Enable Zero-Config Xcode Cloud via `gh` Fallback** to check Xcode Cloud builds when the ASC API is unconfigured or returns no builds. BuildBeacon uses `gh repo list` to find recent repositories and reads their GitHub Checks.",
      s4Title: "Daily Workflow & Keyboard Shortcuts",
      s4Intro:
        "The Dock icon shows the active build count. A checkmark means the latest builds passed. A cross indicates a failure.",
      s4L1: "Use **Filter by Project** in the main window or **Projects** in the menu bar to select multiple projects. Combine the selection with search and status filters.",
      s4L2: "Click a project header to see **Project Run History**, including success rate, average duration, and the last 14 runs.",
      s4L3: "Click any build row in the overview or history to open the in-app **Build Detail View**. Follow live Xcode Cloud actions or GitHub Actions jobs and steps. For failures, inspect compiler errors and choose **Copy for Agent**. Use **Open** to view the run in your browser.",
      s4L4: "Choose **Window › Pin Window on Top** (⇧⌘P) to keep the window visible. Drag the bottom edge of the menu bar popover to resize it. Double-click the edge to reset its height.",
      kb1: "Search projects & workflows",
      kb2: "Refresh build status now",
      kb3: "Open Main Window",
      kb4: "Open Settings",
      kb5: "Pin Window on Top",
      s5Title: "Wait for a Build and Diagnose Failures",
      s5Intro:
        "Keep **BuildBeacon.app** running to update `~/.buildbeacon/state.json`. Run `buildbeacon wait` in the background for the current commit. If the build fails, use `buildbeacon errors` to read cached compiler errors, failed tests, or failed jobs and steps.",
      s5Note:
        "A **✦ Agent** badge marks a watched build. The `wait` command exits with `0` for success, `1` for failure or cancellation, `2` for an invalid option, or `124` if no matching build finishes before the timeout.",
      s6Title: "Privacy, Security & FAQ",
      s6L1: "**Does BuildBeacon collect analytics or use a relay server?** No. BuildBeacon queries Apple and GitHub from your Mac and collects no telemetry.",
      s6L2: "**Why might macOS ask for Keychain access after a local build?** Official releases since `v0.5.3` are Developer ID signed and Apple notarized. macOS may ask you to grant access again if you replace the app with a local build.",
      s6L3: "**My project isn't showing up.** Check **Settings › ASC API** under **Discovered Projects**. Verify that your key has the *Developer* role and that the app has an Xcode Cloud workflow.",
      footerNote: "Free & source-available (MITNC-1.1). Independent of Apple Inc.",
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
        "连接 Xcode Cloud，按需启用 GitHub Actions，在应用或终端中排查构建失败的原因。",
      tocTitle: "本页目录",
      toc1: "01 · 安装与显示模式",
      toc2: "02 · 配置 ASC API 密钥",
      toc3: "03 · GitHub CLI 与 Actions",
      toc4: "04 · 日常使用与快捷键",
      toc5: "05 · Coding Agent 接入",
      toc6: "06 · 隐私与常见问题",
      s1Title: "安装与选择显示模式",
      s1Intro:
        "前往 GitHub Releases 下载经 Apple 公证的通用 macOS 压缩包（macOS 15+，支持 Apple Silicon 与 Intel），解压后将 `BuildBeacon.app` 拖入 `/Applications`。",
      s1L1: "打开 **BuildBeacon**。默认使用 **Dock Only** 模式，不占用菜单栏。",
      s1L2: "在 **Settings (⌘,) › General** 中选择 **Dock Only**、**Dock & Menu Bar** 或 **Menu Bar Only**。也可开启 **Launch at Login**，让应用在登录时启动。",
      s1L3: "选择 **BuildBeacon › Check for Updates…**，通过 Sparkle 2 检查经 Ed25519 签名的更新。",
      s1BuildLocal: "也可运行以下命令，在本地编译并安装 macOS 应用和 `buildbeacon` CLI。",
      s2Title: "通过 App Store Connect 连接 Xcode Cloud",
      s2Intro:
        "BuildBeacon 用一把 App Store Connect API 密钥发现团队有权访问的 Xcode Cloud 项目。",
      s2L1: "登录 **App Store Connect**，进入 **用户和访问 › 集成 › App Store Connect API**。",
      s2L2: "点击 **生成 API 密钥**，为密钥取名（如 `BuildBeacon`），选择 **Developer（开发者）** 角色。",
      s2L3: "下载 `AuthKey_XXXXXXXXXX.p8` 文件（Apple 仅允许下载一次），并复制 **Issuer ID** 和 **Key ID**。",
      s2L4: "打开 **Settings (⌘,) › ASC API**，填入两个 ID，点击 **Choose .p8 File…** 选择私钥文件。",
      s2L5: "先点击 **Test Connection**，再点击 **Save to Keychain**。在 **Discovered Projects** 查看项目列表。",
      s2Budget: "如需估算 Xcode Cloud 每月计算时长，开启 **Show monthly compute budget strip**，设置套餐和重置日。点击预算条查看每日用量图和各项目占比，选择 **Calibrate** 并输入 App Store Connect 中本周期的实际用量进行校准。",
      s2Callout:
        "BuildBeacon 将 `.p8` 私钥保存在 macOS 钥匙串中。**Keychain** 状态卡只显示 Key ID 和部分隐藏的 Issuer ID，私钥内容保持隐藏。",
      s3Title: "GitHub CLI 与 GitHub Actions",
      s3Intro:
        "先确认本机 `gh` 已登录，再打开 **Settings › GitHub**。以下两项可单独启用，BuildBeacon 不保存 GitHub 令牌。",
      s3L1: "在 **GitHub Actions CI/CD** 中开启 **Monitor GitHub Actions Workflows**。输入 `owner/repo` 并点击 **Add**，或点击 **Scan Repos** 从本机 `gh` 账号勾选仓库。只会监控所选仓库的 Actions 工作流。",
      s3L2: "开启 **Enable Zero-Config Xcode Cloud via `gh` Fallback** 后，如果未配置 ASC API 或未获取到构建，BuildBeacon 会通过 `gh repo list` 列出最近的仓库，并从 GitHub Checks 读取 Xcode Cloud 构建状态。",
      s4Title: "日常使用与快捷键",
      s4Intro:
        "Dock 图标显示活跃构建数。对勾表示最近的构建都已通过，叉号表示有构建失败。",
      s4L1: "在主窗口点击 **Filter by Project** 或在菜单栏点击 **Projects** 多选项目，再结合搜索和状态筛选构建。",
      s4L2: "点击项目标题进入 **Project Run History**，查看成功率、平均耗时和最近 14 次构建的状态。",
      s4L3: "点击总览或历史中的任意构建行，在应用内打开 **Build Detail View**。可实时查看 Xcode Cloud 任务或 GitHub Actions 作业和步骤。构建失败时可查看编译错误，点击 **Copy for Agent** 复制诊断信息。点击 **Open** 在浏览器中查看该次构建。",
      s4L4: "选择 **Window › Pin Window on Top**（⇧⌘P）置顶窗口。拖动菜单栏弹窗底边调整高度，双击底边恢复默认高度。",
      kb1: "搜索项目与工作流",
      kb2: "立即刷新构建状态",
      kb3: "打开主窗口",
      kb4: "打开设置",
      kb5: "窗口置顶固定",
      s5Title: "等待构建完成并排查失败原因",
      s5Intro:
        "保持 **BuildBeacon.app** 运行，以更新 `~/.buildbeacon/state.json`。在后台运行 `buildbeacon wait` 等待当前提交的构建完成。失败后用 `buildbeacon errors` 查看缓存的编译错误、失败测试或失败的作业和步骤。",
      s5Note:
        "**✦ Agent** 标记表示有编码助手在等待该构建。`wait` 的退出码为 `0`（成功）、`1`（失败或取消）、`2`（无效选项）或 `124`（等待匹配的构建完成时超时）。",
      s6Title: "隐私、安全与常见问题",
      s6L1: "**BuildBeacon 会收集统计数据或通过中转服务器查询吗？** 不会。BuildBeacon 从本机查询 Apple 和 GitHub，不收集遥测数据。",
      s6L2: "**为什么本地编译后 macOS 可能再次请求钥匙串权限？** 自 `v0.5.3` 起，官方发布版均采用 Developer ID 签名并经 Apple 公证。用本地构建替换应用后，macOS 可能需要你重新授权。",
      s6L3: "**找不到我的项目怎么办？** 在 **Settings › ASC API** 查看 **Discovered Projects**，确认密钥具备 *Developer* 角色，且该应用已配置 Xcode Cloud 工作流。",
      footerNote: "免费，源码可查（MITNC-1.1）。本项目与 Apple Inc. 无关。",
      footerHome: "← 返回首页"
    }
  };

  const $langBtn = document.getElementById("langToggle");
  const $themeBtn = document.getElementById("themeToggle");

  // Only these three delimiters create elements. Everything else stays text.
  function inlineText(text) {
    const fragment = document.createDocumentFragment();
    let start = 0;
    for (const match of text.matchAll(/(`|\*\*|\*)(.+?)\1/g)) {
      const [, mark, value] = match;
      const node = document.createElement(mark === "`" ? "code" : mark === "**" ? "strong" : "em");
      node.append(mark === "`" ? value : inlineText(value));
      fragment.append(text.slice(start, match.index), node);
      start = match.index + match[0].length;
    }
    fragment.append(text.slice(start));
    return fragment;
  }

  function applyLang(lang) {
    const dict = lang === "zh" ? I18N.zh : I18N.en;
    document.documentElement.lang = lang === "zh" ? "zh-CN" : "en";
    document.querySelectorAll("[data-i18n]").forEach((el) => {
      const key = el.dataset.i18n;
      if (dict[key]) el.replaceChildren(inlineText(dict[key]));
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
