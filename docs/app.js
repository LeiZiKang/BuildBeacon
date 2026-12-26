(() => {
  const I18N = {
    en: {
      navPreview: "Preview",
      navGuide: "Guide",
      navFeatures: "Features",
      navChangelog: "Changelog",
      eyebrow: "OPEN-SOURCE MACOS MONITOR FOR XCODE CLOUD",
      heroLine1: "Every Xcode Cloud build,",
      heroLine2: "quietly in one place.",
      heroSub:
        "A restrained native SwiftUI monitor for multi-project Apple developers. Live animated Dock icon, calm editorial wallboard, full run history, and zero-polling coding-agent wakeup.",
      ctaDownload: "Download Latest macOS App",
      ctaGuide: "Read the Guide →",
      trustMit: "Free & MITNC-1.1",
      trustSwift: "Pure SwiftUI · macOS 15+",
      trustDock: "Dock-Only by Default",
      trustLocal: "Keychain-Only Credentials",
      trustSparkle: "Sparkle 2 Auto-Updates",
      simTrigger: "+ Trigger Build",
      simFinish: "✓ Finish One",
      simFail: "✕ Fail One",
      simReset: "Reset",
      featuresHeading: "Designed to stay out of your way",
      featuresGuideLink: "Full usage guide →",
      f1Title: "Live Animated Dock Icon",
      f1Body:
        "Runs in Dock Only mode by default so your menu bar stays clean. A spinning ring with active count morphs to ✓ or ✕ when builds settle.",
      f2Title: "Editorial Single-Column Wallboard",
      f2Body:
        "No neon borders or sidebar clutter. Real app icons, monochrome segmented filters, subtle status accents, and instant ⌘F search.",
      f3Title: "Project Run History",
      f3Body:
        "Click any project to inspect success rate, average duration, a 14-run health strip, and per-workflow filtering — then jump straight to logs.",
      f4Title: "One ASC Key or gh CLI",
      f4Body:
        "Drop a single read-only App Store Connect .p8 key to auto-discover every team app, or start zero-config with your local gh CLI.",
      f5Title: "Reactive Coding-Agent Wakeup",
      f5Body:
        "Run `buildbeacon wait --commit <sha>` in the background to wake your coding agent when a build finishes. Inspect failures with `buildbeacon errors`.",
      f6Title: "100% Local & Auditable",
      f6Body:
        "ES256 JWTs are signed locally with Apple CryptoKit from macOS Keychain. Zero telemetry, zero relay servers, Ed25519-signed Sparkle updates.",
      changelogHeading: "Update Cadence & Changelog",
      changelogAll: "All Releases →",
      chartBars: "Commits",
      chartLine: "Cumulative",
      chartDot: "Release",
      cl057:
        "Replaced SwiftUI MenuBarExtra with a native AppKit NSStatusItem + NSPopover controller to eliminate foreground launch recursion crashes on macOS 27.",
      cl056:
        "Isolated BuildBeaconApp.body and BuildBeaconCommands from background polling state to eliminate a SwiftUI AppGraph stack-overflow crash on launch in notarized Release builds.",
      cl055:
        "Fixed a Swift 6 MainActor isolation crash on launch in Release builds when requesting macOS notification authorization.",
      cl054:
        "Added a Pin Window on Top toggle (⇧⌘P) in the Main Window and Project Run History toolbars to keep BuildBeacon floating above other windows, plus automatic Pages appcast redeployment on release.",
      cl053:
        "Apple Developer ID signed & notarized Universal macOS binaries (Apple Silicon + Intel) for both BuildBeacon.app and the buildbeacon CLI, plus full SEO/GSO metadata and social preview cards.",
      cl052:
        "Refined Editorial UI micro-details with monochrome segmented controls, unified obsidian beacon app icon, redesigned interactive GitHub Pages + dedicated Usage Guide, and hardened Pages CI.",
      cl051:
        "Added Discovered Projects list under Settings › ASC API to verify every Xcode Cloud product covered by your API key, plus bundled public Agent Skill.",
      cl050:
        "Live animated Dock icon with active build count, single-column Linear-inspired Editorial Main Window redesign, and inline relative sync time.",
      cl041:
        "Native Launch at Login via SMAppService, Sparkle 2 Ed25519-signed automatic updates, and clickable Project Run History with 14-run health timeline.",
      footerNote: "Independent open-source project. Not affiliated with Apple Inc.",
      footerGuide: "Usage Guide"
    },
    zh: {
      navPreview: "交互预览",
      navGuide: "使用指南",
      navFeatures: "核心特性",
      navChangelog: "更新记录",
      eyebrow: "开源 MACOS XCODE CLOUD 构建监视器",
      heroLine1: "所有 Xcode Cloud 构建，",
      heroLine2: "安静地收在一处。",
      heroSub:
        "为多项目 Apple 开发者打造的克制原生 SwiftUI 工具。实时动态 Dock 图标、单栏 Editorial 看板、完整构建历史，以及零轮询 Coding Agent 唤醒。",
      ctaDownload: "下载最新 macOS 版",
      ctaGuide: "查看使用指南 →",
      trustMit: "免费公开源码 · MITNC-1.1",
      trustSwift: "纯 SwiftUI · macOS 15+",
      trustDock: "默认仅 Dock 模式",
      trustLocal: "凭证仅存本地钥匙串",
      trustSparkle: "Sparkle 2 自动更新",
      simTrigger: "+ 触发构建",
      simFinish: "✓ 完成一条",
      simFail: "✕ 模拟失败",
      simReset: "重置",
      featuresHeading: "克制、安静，不打扰你的工作流",
      featuresGuideLink: "完整使用指南 →",
      f1Title: "实时动态 Dock 图标",
      f1Body:
        "默认仅 Dock 模式，不占菜单栏空间。运行中显示旋转蓝环与并发数，全部通过后切为绿色 ✓，失败时标红 ✕。",
      f2Title: "Editorial 单栏看板",
      f2Body:
        "去掉花哨边框和冗余侧栏。自动解析真实 App Icon、黑白克制分段筛选、2px 左侧状态细条与 ⌘F 秒级搜索。",
      f3Title: "项目构建历史钻取",
      f3Body:
        "点击任意项目头即可查看成功率、平均耗时、最近 14 次健康柱状条与工作流筛选，点击单条直达日志。",
      f4Title: "单把 ASC Key 或 gh CLI 零配置",
      f4Body:
        "导入一把只读 App Store Connect .p8 密钥自动发现团队所有项目，也可直接复用本机已登录的 gh CLI。",
      f5Title: "Coding Agent 响应式唤醒",
      f5Body:
        "在后台运行 `buildbeacon wait --commit <sha>`，构建结束时自动唤醒编码助手。用 `buildbeacon errors` 查看失败原因。",
      f6Title: "100% 本地与可审计",
      f6Body:
        "ES256 JWT 使用 Apple CryptoKit 本地签发、私钥存 macOS Keychain。无埋点、无中转服务器，支持 Ed25519 签名自动更新。",
      changelogHeading: "更新频率与版本记录",
      changelogAll: "全部版本 →",
      chartBars: "提交次数",
      chartLine: "累计提交",
      chartDot: "版本发布",
      cl057:
        "将 SwiftUI MenuBarExtra 替换为原生 AppKit NSStatusItem + NSPopover 控制器并异步派发呈现更新，彻底解决 macOS 27 前台启动时的 AppGraph 递归闪退。",
      cl056:
        "将 BuildBeaconApp.body 与菜单栏 Commands 从后台轮询状态隔离，根治公证 Release 包在 macOS 27 上启动时的 SwiftUI AppGraph 递归栈溢出闪退。",
      cl055:
        "修复 Release 版本在 Swift 6 下请求通知权限时因后台 XPC 回调触发 @MainActor 隔离断言导致的启动闪退。",
      cl054:
        "主窗口与项目历史顶栏新增窗口置顶 Pin 按钮（⇧⌘P），一键固定在屏幕最上方并持久化状态；同时补齐发版后 GitHub Pages 自动刷新 appcast.xml。",
      cl053:
        "官方 Release 升级为 Apple Developer ID 签名与公证的 Universal 通用版（Apple Silicon + Intel，覆盖 App 与 CLI），并补齐 SEO/GSO 与社交预览卡片。",
      cl052:
        "打磨 Editorial 单栏 UI 细节与黑白克制分段控件、全套统一暗黑渐变光环云图标、重构 GitHub Pages 官网与独立中英双语使用指南页，并修复 Pages 自动部署流水线。",
      cl051:
        "Settings › ASC API 新增「Discovered Projects」自动发现列表，一眼确认 API Key 覆盖的所有 Xcode Cloud 项目，并内置公开 Agent Skill。",
      cl050:
        "全新实时动态 Dock 图标、Linear 风格单栏 Editorial 主窗口重塑，以及顶栏相对同步时间。",
      cl041:
        "原生 SMAppService 开机自启动、Sparkle 2 + Ed25519 自动更新流水线，以及可点击钻取的项目构建历史页。",
      footerNote: "独立开源项目，与 Apple Inc. 无关。",
      footerGuide: "使用指南"
    }
  };

  const INITIAL_PROJECTS = [
    {
      id: "harbor",
      name: "Harbor Weather",
      initials: "HW",
      color: "linear-gradient(135deg, #28a6d6, #146a9c)",
      branch: "main",
      runs: [
        { id: "h-87", workflow: "Nightly Beta", num: 87, state: "queued", msg: "Refine precipitation radar caching window", dur: "24s", time: "Just now" }
      ]
    },
    {
      id: "pebble",
      name: "Pebble Timer",
      initials: "PT",
      color: "linear-gradient(135deg, #eb577a, #ad2b52)",
      branch: "release/1.4",
      runs: [
        { id: "p-19", workflow: "Default · iOS + watchOS", num: 19, state: "running", msg: "Add Live Activity countdown tint and watch complication", dur: "1m 28s", time: "1m ago" }
      ]
    },
    {
      id: "kestrel",
      name: "Kestrel Notes",
      initials: "KN",
      color: "linear-gradient(135deg, #3894fa, #1c56d1)",
      branch: "main",
      runs: [
        { id: "k-42", workflow: "Archive - iOS & TestFlight", num: 42, state: "running", msg: "Improve markdown table sync and keyboard shortcuts", dur: "3m 34s", time: "3m ago", agent: "Coding Agent · Markdown Sync" },
        { id: "k-41", workflow: "Archive - iOS & TestFlight", num: 41, state: "succeeded", msg: "Fix iCloud merge conflict badge layout", dur: "6m 28s", time: "1h ago" },
        { id: "k-40", workflow: "Archive - macOS", num: 40, state: "succeeded", msg: "Refine split view sidebar material and focus ring", dur: "4m 50s", time: "5h ago" },
        { id: "k-39", workflow: "Archive - iOS & TestFlight", num: 39, state: "failed", msg: "Add column resize gesture recognizer to table view", dur: "4m 15s", time: "11h ago" },
        { id: "k-38", workflow: "Archive - iOS & TestFlight", num: 38, state: "succeeded", msg: "Reduce SwiftData fetch batch overhead on launch", dur: "5m 20s", time: "Yesterday" }
      ]
    },
    {
      id: "loom",
      name: "Loom Camera",
      initials: "LC",
      color: "linear-gradient(135deg, #27b4d4, #14709e)",
      branch: "feat/raw-lut",
      runs: [
        { id: "l-15", workflow: "Release Candidate", num: 15, state: "failed", msg: "Metal LUT pipeline shader compilation fix", dur: "4m 20s", time: "33m ago" }
      ]
    }
  ];

  let projects = structuredClone(INITIAL_PROJECTS);
  let activeFilter = "all";
  let selectedProjectId = null;
  let searchOpen = false;
  let searchQuery = "";
  let triggerCounter = 43;

  const $stage = document.getElementById("windowStage");
  const $windowTitle = document.getElementById("windowTitle");
  const $dockTile = document.getElementById("dockTile");
  const $dockRing = document.getElementById("dockRing");
  const $dockGlyph = document.getElementById("dockGlyph");
  const $dockSub = document.getElementById("dockSub");

  function getStats() {
    let running = 0;
    let queued = 0;
    let failedLatest = 0;
    for (const p of projects) {
      if (p.runs[0]?.state === "failed") failedLatest++;
      for (const r of p.runs) {
        if (r.state === "running") running++;
        else if (r.state === "queued") queued++;
      }
    }
    return { running, queued, active: running + queued, failedLatest };
  }

  function updateDockPreview(stats) {
    $dockTile.className = "dock-tile";
    if (stats.active > 0) {
      $dockRing.style.display = "block";
      $dockGlyph.textContent = String(stats.active);
      $dockSub.textContent =
        stats.running > 0 && stats.queued > 0
          ? `${stats.running} running · ${stats.queued} queued`
          : stats.running > 0
            ? `${stats.running} running`
            : `${stats.queued} queued`;
    } else if (stats.failedLatest > 0) {
      $dockTile.classList.add("failed");
      $dockRing.style.display = "none";
      $dockGlyph.textContent = "✕";
      $dockSub.textContent = `${stats.failedLatest} failed`;
    } else {
      $dockTile.classList.add("succeeded");
      $dockRing.style.display = "none";
      $dockGlyph.textContent = "✓";
      $dockSub.textContent = "All clear";
    }
  }

  function statusMarkHTML(state) {
    if (state === "running") return '<span class="status-mark"><span class="mark-running"></span></span>';
    if (state === "queued") return '<span class="status-mark"><span class="mark-queued"></span></span>';
    if (state === "failed") return '<span class="status-mark mark-failed">✕</span>';
    return '<span class="status-mark mark-succeeded">✓</span>';
  }

  function renderBuildRow(r) {
    const durClass = r.state === "running" ? "running" : r.state === "queued" ? "queued" : "";
    const agent = r.agent ? `<span class="agent-pill">✦ ${r.agent}</span>` : "";
    return `
      <div class="build-row state-${r.state}">
        <div class="build-row-left">
          ${statusMarkHTML(r.state)}
          <div class="build-info">
            <div class="build-title-line">
              <span class="build-title">${r.workflow}</span>
              <span class="build-num mono">#${r.num}</span>
              ${agent}
            </div>
            <div class="build-msg">${r.msg}</div>
          </div>
        </div>
        <div class="build-right">
          <div class="build-dur mono ${durClass}">${r.dur}</div>
          <div class="build-time">${r.time}</div>
        </div>
      </div>`;
  }

  function renderOverview() {
    const stats = getStats();
    updateDockPreview(stats);
    $windowTitle.textContent = "BuildBeacon";

    const headerState = stats.running > 0 ? "running" : stats.queued > 0 ? "queued" : stats.failedLatest > 0 ? "failed" : "succeeded";
    const headerTitle =
      stats.running > 0
        ? `${stats.running} running`
        : stats.queued > 0
          ? `${stats.queued} queued`
          : stats.failedLatest > 0
            ? `${stats.failedLatest} failed`
            : "All clear";
    const headerQueued =
      stats.running > 0 && stats.queued > 0
        ? `<span style="opacity:.35">·</span><span class="ed-status-queued">${stats.queued} queued</span>`
        : "";

    const q = searchQuery.trim().toLowerCase();
    const visibleProjects = projects
      .map((p) => {
        let runs = p.runs.slice(0, 2);
        if (activeFilter === "active") runs = p.runs.filter((r) => r.state === "running" || r.state === "queued");
        if (activeFilter === "failed") runs = p.runs.filter((r) => r.state === "failed");
        if (q) {
          runs = runs.filter(
            (r) =>
              p.name.toLowerCase().includes(q) ||
              p.branch.toLowerCase().includes(q) ||
              r.workflow.toLowerCase().includes(q) ||
              r.msg.toLowerCase().includes(q)
          );
        }
        return { ...p, runs };
      })
      .filter((p) => p.runs.length > 0);

    const sectionsHTML = visibleProjects.length
      ? visibleProjects
          .map(
            (p) => `
            <div class="proj-section">
              <button class="proj-head" type="button" data-project="${p.id}">
                <span class="proj-head-left">
                  <span class="proj-monogram" style="background:${p.color}">${p.initials}</span>
                  <span class="proj-name">${p.name}</span>
                  <span class="proj-branch mono">${p.branch}</span>
                </span>
                <span class="proj-history-link">History ›</span>
              </button>
              <div class="proj-card">${p.runs.map(renderBuildRow).join("")}</div>
            </div>`
          )
          .join("")
      : `<div style="text-align:center;padding:36px 12px;color:var(--text-2);font-size:13px;">All clear — no builds match this filter.</div>`;

    $stage.innerHTML = `
      <div class="ed-topbar">
        <div class="ed-status">
          ${statusMarkHTML(headerState)}
          <span>${headerTitle}</span>
          ${headerQueued}
        </div>
        <div class="ed-seg" role="tablist">
          <button class="ed-seg-btn ${activeFilter === "all" ? "active" : ""}" data-filter="all" type="button">All</button>
          <button class="ed-seg-btn ${activeFilter === "active" ? "active" : ""}" data-filter="active" type="button">
            ${stats.active > 0 ? '<span class="seg-dot running"></span>' : ""}
            <span>Active</span>
            ${stats.active > 0 ? `<span class="seg-count">${stats.active}</span>` : ""}
          </button>
          <button class="ed-seg-btn ${activeFilter === "failed" ? "active" : ""}" data-filter="failed" type="button">
            ${stats.failedLatest > 0 ? '<span class="seg-dot failed"></span>' : ""}
            <span>Failed</span>
            ${stats.failedLatest > 0 ? `<span class="seg-count">${stats.failedLatest}</span>` : ""}
          </button>
        </div>
        <div class="ed-tools">
          <span class="mono">↻ 42s ago</span>
          <button id="btnToggleSearch" class="ghost-btn" type="button" title="Search (⌘F)">⌕</button>
        </div>
      </div>
      ${
        searchOpen
          ? `<div class="ed-search-wrap"><input id="winSearch" class="ed-search-input" type="search" placeholder="Filter projects, branches, or workflows…" value="${searchQuery.replace(/"/g, "&quot;")}" /></div>`
          : ""
      }
      <div class="ed-body">${sectionsHTML}</div>
    `;

    $stage.querySelectorAll("[data-filter]").forEach((btn) => {
      btn.addEventListener("click", () => {
        activeFilter = btn.dataset.filter;
        renderOverview();
      });
    });

    $stage.querySelectorAll("[data-project]").forEach((btn) => {
      btn.addEventListener("click", () => {
        selectedProjectId = btn.dataset.project;
        renderDetail();
      });
    });

    const $toggleSearch = document.getElementById("btnToggleSearch");
    $toggleSearch?.addEventListener("click", () => {
      searchOpen = !searchOpen;
      if (!searchOpen) searchQuery = "";
      renderOverview();
      if (searchOpen) document.getElementById("winSearch")?.focus();
    });

    const $search = document.getElementById("winSearch");
    $search?.addEventListener("input", (e) => {
      searchQuery = e.target.value;
      renderOverview();
      const input = document.getElementById("winSearch");
      if (input) {
        input.focus();
        input.setSelectionRange(input.value.length, input.value.length);
      }
    });
  }

  function renderDetail() {
    const p = projects.find((item) => item.id === selectedProjectId);
    if (!p) {
      selectedProjectId = null;
      return renderOverview();
    }
    updateDockPreview(getStats());
    $windowTitle.textContent = `BuildBeacon — ${p.name}`;

    const completed = p.runs.filter((r) => r.state === "succeeded" || r.state === "failed");
    const passed = completed.filter((r) => r.state === "succeeded").length;
    const rate = completed.length ? Math.round((passed / completed.length) * 100) : 100;
    const bars = [...p.runs]
      .reverse()
      .map((r) => {
        const col =
          r.state === "running"
            ? "var(--running)"
            : r.state === "queued"
              ? "var(--queued)"
              : r.state === "failed"
                ? "var(--failed)"
                : "var(--succeeded)";
        return `<span class="health-bar" style="background:${col}" title="#${r.num} · ${r.state}"></span>`;
      })
      .join("");

    $stage.innerHTML = `
      <div class="ed-topbar">
        <button id="btnBack" class="ghost-btn" type="button">‹ All Projects</button>
        <div class="ed-tools">
          <span class="mono">${p.branch}</span>
        </div>
      </div>
      <div class="ed-body">
        <div style="display:flex;align-items:center;gap:14px;">
          <span class="proj-monogram" style="width:44px;height:44px;border-radius:11px;font-size:17px;background:${p.color}">${p.initials}</span>
          <div>
            <div style="font-size:19px;font-weight:700;letter-spacing:-0.02em;">${p.name}</div>
            <div style="font-size:12px;color:var(--text-2);">App Store Connect · <span class="mono">${p.branch}</span></div>
          </div>
        </div>
        <div class="detail-metrics">
          <div class="metric-cell">
            <div class="metric-label">Success Rate</div>
            <div class="metric-val" style="color:${rate >= 85 ? "var(--succeeded)" : rate >= 60 ? "var(--queued)" : "var(--failed)"}">${rate}%</div>
          </div>
          <div class="metric-cell">
            <div class="metric-label">Avg Duration</div>
            <div class="metric-val">4m 46s</div>
          </div>
          <div class="metric-cell">
            <div class="metric-label">Loaded Runs</div>
            <div class="metric-val">${p.runs.length}</div>
          </div>
          <div class="metric-cell">
            <div class="metric-label">Recent Runs <span style="color:var(--text-3)">Oldest → Latest</span></div>
            <div class="health-bars">${bars}</div>
          </div>
        </div>
        <div class="proj-card">${p.runs.map(renderBuildRow).join("")}</div>
      </div>
    `;

    document.getElementById("btnBack")?.addEventListener("click", () => {
      selectedProjectId = null;
      renderOverview();
    });
  }

  function render() {
    if (selectedProjectId) renderDetail();
    else renderOverview();
  }

  // Simulation controls
  document.getElementById("btnTrigger")?.addEventListener("click", () => {
    const target = projects[2]; // Kestrel Notes
    target.runs.unshift({
      id: `k-${triggerCounter}`,
      workflow: "Archive - macOS",
      num: triggerCounter++,
      state: "running",
      msg: "Triggered Xcode Cloud archive from main",
      dur: "12s",
      time: "Just now"
    });
    render();
  });

  document.getElementById("btnFinish")?.addEventListener("click", () => {
    for (const p of projects) {
      const active = p.runs.find((r) => r.state === "running" || r.state === "queued");
      if (active) {
        active.state = "succeeded";
        active.dur = "4m 18s";
        break;
      }
    }
    render();
  });

  document.getElementById("btnFail")?.addEventListener("click", () => {
    for (const p of projects) {
      const active = p.runs.find((r) => r.state === "running" || r.state === "queued");
      if (active) {
        active.state = "failed";
        active.dur = "2m 54s";
        break;
      }
    }
    render();
  });

  document.getElementById("btnReset")?.addEventListener("click", () => {
    projects = structuredClone(INITIAL_PROJECTS);
    activeFilter = "all";
    selectedProjectId = null;
    searchOpen = false;
    searchQuery = "";
    render();
  });

  // Theme & Language persistence
  const $langBtn = document.getElementById("langToggle");
  const $themeBtn = document.getElementById("themeToggle");

  const chart = document.getElementById("cadenceChart");
  let cadenceData;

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
    if (cadenceData) renderCadence(cadenceData);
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

  applyTheme(localStorage.getItem("bb_theme") || "dark");
  applyLang(localStorage.getItem("bb_lang") || "en");

  // Build SVG nodes directly so dates and milestone names stay plain text.
  function svgNode(tag, attrs, text) {
    const node = document.createElementNS("http://www.w3.org/2000/svg", tag);
    for (const [key, value] of Object.entries(attrs)) node.setAttribute(key, value);
    if (text != null) node.textContent = text;
    return node;
  }

  function renderCadence(data) {
    const daily = Array.isArray(data.days);
    const days = daily ? data.days : data.weeks;
    if (!chart || !Array.isArray(days) || !days.length) return;

    const zh = document.documentElement.lang === "zh-CN";
    const releases = data.totalReleases;
    const summary = zh
      ? `${data.totalCommits || 0} 次提交 · ${data.activeDays || 0} 个活跃日${releases ? " · " + releases + " 次发布" : ""}`
      : `${data.totalCommits || 0} commits · ${data.activeDays || 0} active days${releases ? " · " + releases + " releases" : ""}`;
    chart.hidden = false;
    document.getElementById("cadenceSummary").textContent = summary;
    const svg = chart.querySelector("svg");
    const label = zh ? (daily ? "每日提交与累计趋势" : "每周提交与累计趋势")
      : (daily ? "Daily commits and cumulative trend" : "Weekly commits and cumulative trend");
    svg.setAttribute("aria-label", `${label} · ${summary}`);

    // Older weekly snapshots only supplied per-period counts.
    let total = 0;
    const totals = days.map(d => (total = d.cumulative ?? total + (d.commits || 0)));
    const maxCount = Math.max(1, ...days.map(d => d.commits || 0));
    const maxTotal = Math.max(1, ...totals);
    const width = chart.clientWidth;
    if (width < 44) return;
    // Reserve half a date label at either end, even on a narrow screen.
    const step = Math.min(width / days.length, (width - 44) / Math.max(1, days.length - 1));
    const barWidth = Math.min(32, step * 0.6);
    const baseline = 108;
    const points = [];
    const markers = [];
    const plot = document.createDocumentFragment();
    plot.append(svgNode("line", { x1: 0, x2: width, y1: baseline, y2: baseline, stroke: "var(--border-strong)" }));

    let lastTick = -Infinity;
    days.forEach((d, i) => {
      const commits = d.commits || 0;
      const date = String(d.date || d.week || d.label || "");
      const title = `${date}: ${commits} commits${d.milestone ? " · " + d.milestone : ""}`;
      const x = width / 2 + (i - (days.length - 1) / 2) * step;
      const height = Math.max(3, 84 * commits / maxCount);
      const y = baseline - 92 * totals[i] / maxTotal;
      points.push(`${x},${y}`);
      const bar = svgNode("rect", {
        x: x - barWidth / 2, y: baseline - height, width: barWidth, height, rx: 3,
        fill: commits ? "var(--running)" : "var(--border-strong)", opacity: 0.8
      });
      bar.append(svgNode("title", {}, title));
      plot.append(bar);
      if (d.milestone) {
        const dot = svgNode("circle", { cx: x, cy: y, r: 4, fill: "var(--succeeded)", stroke: "var(--surface-solid)", "stroke-width": 2 });
        dot.append(svgNode("title", {}, title));
        markers.push(dot);
      }
      if (x - lastTick >= 44 && (commits || i % Math.ceil(days.length / 6) === 0 || i === days.length - 1)) {
        plot.append(svgNode("text", {
          x, y: 128, "text-anchor": "middle", "font-size": 11, fill: "color-mix(in srgb, var(--text-3) 55%, var(--text))"
        }, /^\d{4}-\d{2}-\d{2}$/.test(date) ? date.slice(5) : date));
        lastTick = x;
      }
    });
    plot.append(svgNode("polyline", {
      points: points.join(" "), fill: "none", stroke: "var(--succeeded)", "stroke-width": 2,
      "stroke-linejoin": "round", "pointer-events": "none"
    }), ...markers);
    svg.replaceChildren(plot);
  }

  fetch("changelog-activity.json")
    .then(r => r.ok ? r.json() : null)
    .then(data => {
      if (!chart || !data) return;
      cadenceData = data;
      renderCadence(data);
      new ResizeObserver(() => renderCadence(data)).observe(chart);
    })
    .catch(() => {});

  render();
})();
