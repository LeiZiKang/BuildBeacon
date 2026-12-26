(() => {
  const I18N = {
    en: {
      navPreview: "Preview",
      navGuide: "Guide",
      navFeatures: "Features",
      navChangelog: "Changelog",
      eyebrow: "SOURCE-AVAILABLE MACOS MONITOR · MITNC-1.1",
      heroLine1: "All your builds,",
      heroLine2: "quietly in one place.",
      heroSub:
        "Track Xcode Cloud and opt into GitHub Actions on your Mac. Filter projects, follow live jobs, and see why a build failed without leaving the app.",
      ctaDownload: "Download Latest macOS App",
      ctaGuide: "Read the Guide →",
      trustMit: "Free & source-available (MITNC-1.1)",
      trustSwift: "SwiftUI · macOS 15+",
      trustDock: "Dock-Only by Default",
      trustLocal: "ASC Key in Keychain",
      trustSparkle: "Sparkle 2 Auto-Updates",
      simTrigger: "+ Trigger Build",
      simFinish: "✓ Finish One",
      simFail: "✕ Fail One",
      simReset: "Reset",
      featuresHeading: "Designed to stay out of your way",
      featuresGuideLink: "Full usage guide →",
      f1Title: "Live Dock Icon",
      f1Body:
        "The Dock icon shows the active build count. Enable the menu bar for a resizable popover, or keep the default Dock Only mode.",
      f2Title: "Multi-Project Filters",
      f2Body:
        "Select projects in the main window or menu bar, then filter by status or search with ⌘F. Source badges distinguish projects with the same name.",
      f3Title: "Build Detail View",
      f3Body:
        "Open a project’s history or click any build row to follow jobs and steps. For failures, review compiler errors and choose **Copy for Agent**.",
      f4Title: "Xcode Cloud & GitHub Actions",
      f4Body:
        "Connect Xcode Cloud with one `.p8` key or the `gh` fallback. In **Settings › GitHub**, choose which repositories to monitor for Actions.",
      f5Title: "CLI for Coding Agents",
      f5Body:
        "Run `buildbeacon wait --commit <sha>` in the background to wake your coding agent when a build finishes. Inspect failures with `buildbeacon errors`.",
      f6Title: "Monthly Compute Budget",
      f6Body:
        "Click the Xcode Cloud budget strip for a daily chart and each project’s share. Calibrate the estimate with usage from App Store Connect.",
      changelogHeading: "Update Cadence & Changelog",
      changelogAll: "All Releases →",
      chartBars: "Commits",
      chartLine: "Cumulative",
      chartDot: "Release",
      cl065:
        "See why a GitHub Actions job failed to start. Filter with `--project owner/repo`, wait for active workflows on the same commit, and get more accurate Xcode Cloud compute estimates.",
      cl064:
        "Filter multiple projects across both views, tell providers apart by their badges, and resize the menu bar popover.",
      cl063:
        "Fixed a refresh hang when the GitHub CLI returned large logs. GitHub commands now time out after 30 seconds.",
      cl061:
        "See daily compute estimates and project shares, calibrate against App Store Connect usage, and check your saved key on the **Keychain** card.",
      cl060:
        "Added opt-in GitHub Actions monitoring, the interactive **Build Detail View**, the Xcode Cloud budget strip, and failure reports via `buildbeacon errors`.",
      cl0512:
        "The menu bar cloud now shows the active build count and animates while builds run.",
      cl059:
        "Each project shows when it was last checked and flags stale results or expired credentials.",
      footerNote: "Free & source-available (MITNC-1.1). Independent of Apple Inc.",
      footerGuide: "Usage Guide"
    },
    zh: {
      navPreview: "交互预览",
      navGuide: "使用指南",
      navFeatures: "核心特性",
      navChangelog: "更新记录",
      eyebrow: "源码公开的 macOS 构建监视器 · MITNC-1.1",
      heroLine1: "所有构建，",
      heroLine2: "安静地收在一处。",
      heroSub:
        "在 Mac 上跟踪 Xcode Cloud，按需启用 GitHub Actions。多选项目、跟进实时任务，直接在应用里查看构建失败的原因。",
      ctaDownload: "下载最新 macOS 版",
      ctaGuide: "查看使用指南 →",
      trustMit: "免费，源码可查（MITNC-1.1）",
      trustSwift: "SwiftUI · macOS 15+",
      trustDock: "默认仅 Dock 模式",
      trustLocal: "ASC 密钥存于钥匙串",
      trustSparkle: "Sparkle 2 自动更新",
      simTrigger: "+ 触发构建",
      simFinish: "✓ 完成一条",
      simFail: "✕ 模拟失败",
      simReset: "重置",
      featuresHeading: "克制、安静，不打扰你的工作流",
      featuresGuideLink: "完整使用指南 →",
      f1Title: "动态 Dock 图标",
      f1Body:
        "Dock 图标显示活跃构建数。可启用菜单栏并调整弹窗高度，也可保留默认的仅 Dock 模式。",
      f2Title: "多项目筛选",
      f2Body:
        "在主窗口或菜单栏多选项目，再按状态筛选或用 ⌘F 搜索。来源标记可帮你区分同名项目。",
      f3Title: "构建详情",
      f3Body:
        "打开项目历史或点击任意构建行，实时查看作业和步骤。构建失败后，可查看编译错误并点击 **Copy for Agent** 复制诊断信息。",
      f4Title: "Xcode Cloud 与 GitHub Actions",
      f4Body:
        "通过一把 `.p8` 密钥或 `gh` 备用方式连接 Xcode Cloud。在 **Settings › GitHub** 中选择要监控 Actions 的仓库。",
      f5Title: "编码助手命令行工具",
      f5Body:
        "在后台运行 `buildbeacon wait --commit <sha>`，构建结束时自动唤醒编码助手。用 `buildbeacon errors` 查看失败原因。",
      f6Title: "每月计算时长预算",
      f6Body:
        "点击 Xcode Cloud 预算条查看每日用量图和各项目占比。用 App Store Connect 的实际用量校准估算值。",
      changelogHeading: "更新频率与版本记录",
      changelogAll: "全部版本 →",
      chartBars: "提交次数",
      chartLine: "累计提交",
      chartDot: "版本发布",
      cl065:
        "查看 GitHub Actions 作业未能启动的原因。支持用 `--project owner/repo` 筛选仓库，等待同一提交的活跃工作流完成，并改进了 Xcode Cloud 计算时长估算。",
      cl064:
        "主窗口和菜单栏支持多选项目。可通过来源标记区分同名项目，拖动底边调整菜单栏弹窗高度。",
      cl063:
        "修复 GitHub CLI 返回大量日志时刷新卡住的问题。GitHub 命令现在会在 30 秒后超时。",
      cl061:
        "新增每日计算时长估算图和项目占比，可按 App Store Connect 实际用量校准。**Keychain** 状态卡隐藏已保存的私钥。",
      cl060:
        "新增可选的 GitHub Actions 监控、交互式 **Build Detail View**、Xcode Cloud 预算条和 `buildbeacon errors` 失败诊断。",
      cl0512:
        "菜单栏云朵图标在构建运行时显示活跃构建数和进度动画。",
      cl059:
        "每个项目显示上次检查时间，并提示数据过期或授权失效。",
      footerNote: "免费，源码可查（MITNC-1.1）。本项目与 Apple Inc. 无关。",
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
