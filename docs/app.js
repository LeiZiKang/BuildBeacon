(() => {
  const copy = {
    en: {
      navDemo: "Live Demo",
      navFeatures: "Features",
      navSetup: "Setup",
      navChangelog: "Changelog",
      eyebrow: "OPEN-SOURCE MACOS MONITOR FOR XCODE CLOUD",
      heroTitle: "Know how many Xcode Cloud builds are running — at a glance.",
      heroSub: "Native macOS Main Window & optional Menu Bar monitor covering every app in your Apple Developer team — with per-project app icons, instant search, Dock-only mode, and coding-agent wakeup. 100% local, MIT licensed.",
      ctaDownload: "Download Latest macOS Release",
      ctaGithub: "View on GitHub",
      ctaSetup: "2-Minute Setup",
      trustSwift: "Pure SwiftUI · macOS 15+",
      trustDock: "Main Window + Dock-Only Mode",
      trustLocal: "Keychain-Only Credentials",
      trustZero: "Zero Telemetry or Backend",
      modePopover: "Menu Bar Popover",
      modeWallboard: "Main Window",
      simDockOnlyOn: "Dock Only: On",
      simDockOnlyOff: "Dock Only: Off",
      menubarHiddenNote: "Menu bar item hidden (Dock Only)",
      searchPlaceholder: "Search projects, workflows, branches…",
      simTrigger: "+ Trigger",
      simFinish: "✓ Finish",
      simFail: "! Fail",
      simReset: "Reset",
      featuresHeading: "Built for multi-project Apple developers",
      feat1Title: "Main Window + Dock-Only Mode",
      feat1Body: "Keep your macOS menu bar uncluttered. Run in Dock Only mode with a live active-build badge on the Dock icon, or toggle Dock & Menu Bar / Menu Bar Only anytime.",
      feat2Title: "Project App Icons & Instant Search",
      feat2Body: "Each project block automatically resolves its real macOS/iOS App Icon from installed apps, DerivedData, or App Store Connect — and filters instantly with ⌘F search.",
      feat3Title: "ASC Key or Zero-Config gh CLI",
      feat3Body: "Connect one read-only App Store Connect API key to cover every team app, or start immediately via your local authenticated gh CLI check-runs.",
      feat4Title: "100% Local & Auditable",
      feat4Body: "ES256 JWTs are signed locally with Apple CryptoKit from macOS Keychain. No analytics, no relay server, no third-party packages.",
      feat5Title: "Wake Up Your Coding Agent",
      feat5Body: "Run buildbeacon wait --commit <sha> in any agent's background task or register a targeted webhook. Only the owning agent wakes up on completion — with zero API key exposure.",
      feat6Title: "Unified Local + Public CI/CD",
      feat6Body: "One command (./scripts/ship.sh 0.3.0) tests, rebuilds local /Applications/BuildBeacon.app & CLI, and pushes tags to publish GitHub Releases & GitHub Pages together.",
      setupHeading: "Quick Start",
      step1Title: "Install or Build Locally",
      step1Note: "Or download the prebuilt macOS archive from GitHub Releases (macOS 15+, Xcode 16+).",
      step2Title: "Connect Your Builds",
      step2Body: "Option A (Recommended): Create a read-only Developer API key in App Store Connect › Users and Access › Integrations, then drop the .p8 file into BuildBeacon Settings.",
      step2Alt: "Option B (Instant): Leave GitHub CLI fallback enabled if you are signed into gh auth status.",
      changelogHeading: "Update Cadence & Changelog",
      cl040: "Clickable project cards with full Xcode Cloud Run History (metrics, 14-run health timeline, workflow filters), native 2-column macOS NavigationSplitView UI overhaul, and Sparkle 2 Ed25519-signed auto-updates via GitHub Pages appcast.xml.",
      cl030: "Per-project real App Icons, native ⌘F search, GitHub check-suites queuing support, single-instance guard, and unified local + public CI/CD.",
      cl020: "Cel-shaded Xcode blueprint & forge-hammer App Icon, first-class Main Window mode, Dock Only / Menu Bar Only display modes, and live Dock tile badge.",
      cl010: "Initial open-source release with local CryptoKit App Store Connect API client, zero-config gh CLI mode, Wallboard, and agent-native buildbeacon CLI + hooks.",
      footerNote: "Independent open-source project. Not affiliated with Apple Inc.",
      kpiRunning: "Running",
      kpiQueued: "Queued",
      kpiFailed: "Needs Attention",
      kpiProjects: "Projects",
      filterAll: "All",
      filterActive: "Active",
      filterFailed: "Failed",
      stateRunning: "Running",
      stateQueued: "Queued",
      stateSucceeded: "Succeeded",
      stateFailed: "Failed",
      activeSuffix: "active",
      allClear: "All clear across all projects",
      noMatch: "No project blocks match your search."
    },
    zh: {
      navDemo: "交互演示",
      navFeatures: "核心特性",
      navSetup: "快速上手",
      navChangelog: "更新记录",
      eyebrow: "开源 MACOS XCODE CLOUD 多项目监控仪",
      heroTitle: "一眼看清有几个 Xcode Cloud 正在跑。",
      heroSub: "原生 macOS 主窗口 + 可选菜单栏角标，自动识别每个项目的 App 图标、支持 ⌘F 实时搜索项目卡片、支持仅 Dock 模式不占菜单栏空间，还能唤醒负责构建的 AI Agent。100% 本机运行、MIT 开源。",
      ctaDownload: "下载最新 macOS 发行版",
      ctaGithub: "查看 GitHub 仓库",
      ctaSetup: "2 分钟配置",
      trustSwift: "纯 SwiftUI · macOS 15+",
      trustDock: "完整主窗口 + 仅 Dock 模式",
      trustLocal: "私钥仅存本机 Keychain",
      trustZero: "零追踪 · 零服务器",
      modePopover: "菜单栏弹窗",
      modeWallboard: "主窗口 / 大屏",
      simDockOnlyOn: "仅 Dock：开",
      simDockOnlyOff: "仅 Dock：关",
      menubarHiddenNote: "菜单栏图标已隐藏（仅 Dock 模式）",
      searchPlaceholder: "搜索项目、Workflow、分支…",
      simTrigger: "+ 触发构建",
      simFinish: "✓ 完成下一个",
      simFail: "! 模拟失败",
      simReset: "重置",
      featuresHeading: "为同时开发多个 Apple 项目的开发者打造",
      feat1Title: "完整主窗口 + 仅 Dock 模式",
      feat1Body: "给拥挤的 macOS 菜单栏留出空间。切到仅 Dock 模式后彻底隐藏菜单栏图标，只在 Dock 图标显示实时角标，随时可切回菜单栏。",
      feat2Title: "项目专属 App 图标 + 实时搜索",
      feat2Body: "每个项目卡片自动从已安装 App、Xcode DerivedData 或 App Store Connect 解析真实图标，主窗口按 ⌘F 秒搜任意项目块。",
      feat3Title: "ASC 只读 Key 或零配置 gh CLI",
      feat3Body: "一把只读 API Key 自动覆盖团队全部产品；不想先建 Key 也能直接复用本机已登录的 gh CLI 开箱即用。",
      feat4Title: "100% 本机可审计",
      feat4Body: "使用苹果原生 CryptoKit 在本机签发 ES256 JWT，零第三方依赖、零中转服务器、零埋点上报。",
      feat5Title: "精准唤醒负责该构建的 AI Agent",
      feat5Body: "Agent 推完代码后在后台运行 buildbeacon wait --commit <sha> 或登记定向 Webhook；构建跑完瞬间只唤醒负责该 commit 的 Agent，全程零 Token 轮询、零私钥暴露。",
      feat6Title: "本地 + 公开仓库一体化 CI/CD",
      feat6Body: "一条命令（./scripts/ship.sh 0.3.0）完成单测、本地 /Applications/BuildBeacon.app 与 CLI 升级，并推送 tag 自动发布 GitHub Releases 与更新官网。",
      setupHeading: "快速开始",
      step1Title: "安装或本地一键编译",
      step1Note: "也可以直接从 GitHub Releases 下载预编译好的 macOS 压缩包（macOS 15+、Xcode 16+）。",
      step2Title: "接入构建数据",
      step2Body: "方式 A（推荐）：在 App Store Connect › 用户和访问 › 集成 中创建只读 Developer API Key，把 .p8 文件拖进 BuildBeacon 设置页即可。",
      step2Alt: "方式 B（免配置）：保持 GitHub CLI 回退开启，自动使用本机 gh auth 登录态扫描近期仓库。",
      changelogHeading: "更新频率与版本记录",
      cl040: "点击项目卡片钻取完整 Xcode Cloud Run History（成功率、平均耗时、14 次历史健康条与 Workflow 筛选）、全面重构 macOS 原生双栏 NavigationSplitView 界面，并引入 Sparkle 2 + Ed25519 签名 appcast.xml 自动更新。",
      cl030: "项目专属 App Icon、主窗口 ⌘F 与弹窗实时搜索、GitHub check-suites 排队识别、单实例互斥与本地/公开一体化 CI/CD。",
      cl020: "新增日漫赛璐璐 × Xcode 蓝图锻造锤 App Icon、完整主窗口模式、Dock Only / Menu Bar Only 切换与 Dock 实时角标。",
      cl010: "首个开源版本：CryptoKit 本地签发 ASC JWT 客户端、零配置 gh CLI 回退模式、多项目 Wallboard 及 Agent 唤醒 CLI 与 Hooks。",
      footerNote: "独立开源工具，与 Apple Inc. 无关。",
      kpiRunning: "构建中",
      kpiQueued: "排队中",
      kpiFailed: "需处理",
      kpiProjects: "监控项目",
      filterAll: "全部",
      filterActive: "进行中",
      filterFailed: "失败",
      stateRunning: "构建中",
      stateQueued: "排队中",
      stateSucceeded: "已成功",
      stateFailed: "已失败",
      activeSuffix: "进行中",
      allClear: "全部项目均已绿灯",
      noMatch: "没有匹配该关键词的项目卡片。"
    }
  };

  const projectBadges = {
    "Kestrel Notes": { label: "KN", bg: "linear-gradient(135deg,#3898ff,#174fd6)" },
    "Pebble Timer": { label: "PT", bg: "linear-gradient(135deg,#2bc472,#0f7a4c)" },
    "Harbor Weather": { label: "HW", bg: "linear-gradient(135deg,#22b8cf,#12679e)" },
    "Loom Camera": { label: "LC", bg: "linear-gradient(135deg,#f59f00,#c95610)" },
    "Drift Audio": { label: "DA", bg: "linear-gradient(135deg,#9775fa,#5f3dc4)" }
  };

  function initialBuilds() {
    return [
      { id: "k42", project: "Kestrel Notes", workflow: "Archive - iOS & TestFlight", num: 42, state: "running", branch: "main", sha: "a91f4c2", msg: "Improve markdown table sync and keyboard shortcuts", elapsed: 214 },
      { id: "p19", project: "Pebble Timer", workflow: "Default | iOS + watchOS", num: 19, state: "running", branch: "release/1.4", sha: "3c80be1", msg: "Add Live Activity countdown tint and watch complication", elapsed: 88 },
      { id: "h87", project: "Harbor Weather", workflow: "Nightly Beta", num: 87, state: "queued", branch: "main", sha: "f12d9a0", msg: "Refine precipitation radar caching window", elapsed: 24 },
      { id: "l15", project: "Loom Camera", workflow: "Release Candidate", num: 15, state: "failed", branch: "feat/raw-lut", sha: "7e02b5a", msg: "Metal LUT pipeline shader compilation fix", elapsed: 260 },
      { id: "d108", project: "Drift Audio", workflow: "macOS Direct Release", num: 108, state: "succeeded", branch: "main", sha: "9a4c1d7", msg: "Lower AUv3 buffer latency on Apple Silicon", elapsed: 450 }
    ];
  }

  let lang = "en";
  let viewMode = "wallboard";
  let filter = "all";
  let query = "";
  let dockOnly = false;
  let builds = initialBuilds();
  let nextNum = 43;

  const stage = document.getElementById("demoStage");
  const menubarPill = document.getElementById("menubarPill");
  const menubarCount = document.getElementById("menubarCount");
  const menubarHiddenNote = document.getElementById("menubarHiddenNote");
  const btnDockOnly = document.getElementById("btnDockOnly");
  const searchInput = document.getElementById("demoSearch");
  const langToggle = document.getElementById("langToggle");
  const themeToggle = document.getElementById("themeToggle");

  function t(key) { return copy[lang][key] || key; }

  function fmtDur(sec) {
    const m = Math.floor(sec / 60);
    const s = sec % 60;
    return m > 0 ? `${m}m ${String(s).padStart(2, "0")}s` : `${s}s`;
  }

  function stateLabel(st) {
    return t("state" + st.charAt(0).toUpperCase() + st.slice(1));
  }

  function badgeHTML(project, small) {
    const info = projectBadges[project] || { label: project.slice(0, 2).toUpperCase(), bg: "linear-gradient(135deg,#3898ff,#174fd6)" };
    return `<span class="proj-icon ${small ? "sm" : ""}" style="background:${info.bg}" aria-hidden="true">${info.label}</span>`;
  }

  function summary() {
    const running = builds.filter(b => b.state === "running").length;
    const queued = builds.filter(b => b.state === "queued").length;
    const failed = builds.filter(b => b.state === "failed").length;
    const projects = new Set(builds.map(b => b.project)).size;
    return { running, queued, active: running + queued, failed, projects };
  }

  function headline(s) {
    if (lang === "zh") {
      if (s.running && s.queued) return `${s.running} 个构建中 · ${s.queued} 个排队中`;
      if (s.running) return `${s.running} 个构建进行中`;
      if (s.queued) return `${s.queued} 个构建排队中`;
      if (s.failed) return `${s.failed} 个项目构建失败`;
      return t("allClear");
    }
    if (s.running && s.queued) return `${s.running} running · ${s.queued} queued`;
    if (s.running) return `${s.running} build${s.running > 1 ? "s" : ""} running`;
    if (s.queued) return `${s.queued} build${s.queued > 1 ? "s" : ""} queued`;
    if (s.failed) return `${s.failed} project${s.failed > 1 ? "s" : ""} need attention`;
    return t("allClear");
  }

  function groupBuilds(list) {
    const map = new Map();
    for (const b of list) {
      if (!map.has(b.project)) map.set(b.project, []);
      map.get(b.project).push(b);
    }
    return Array.from(map.entries()).map(([project, items]) => ({
      project,
      items,
      activeCount: items.filter(i => i.state === "running" || i.state === "queued").length,
      hasFail: items.some(i => i.state === "failed")
    })).sort((a, b) => (b.activeCount - a.activeCount) || (Number(b.hasFail) - Number(a.hasFail)));
  }

  function renderBuildRow(b) {
    const active = b.state === "running" || b.state === "queued";
    return `
      <div class="build-row ${active ? "is-active" : ""}">
        <div class="build-row-top">
          <span class="workflow-name">${b.workflow} <span class="mono">#${b.num}</span></span>
          <span class="mono">${fmtDur(b.elapsed)}</span>
        </div>
        <div class="build-row-mid">
          <span class="mono">${b.branch} · ${b.sha}</span>
          <span class="state-badge state-${b.state}">${stateLabel(b.state)}</span>
        </div>
        <div class="commit-msg">${b.msg}</div>
      </div>
    `;
  }

  function render() {
    const s = summary();
    menubarPill.hidden = dockOnly;
    menubarHiddenNote.hidden = !dockOnly;
    btnDockOnly.textContent = dockOnly ? t("simDockOnlyOn") : t("simDockOnlyOff");
    btnDockOnly.classList.toggle("is-on", dockOnly);
    menubarPill.className = "beacon-pill " + (s.active > 0 ? "active" : s.failed > 0 ? "failed" : "clear");
    menubarCount.textContent = s.active > 0 ? String(s.active) : (s.failed > 0 ? "!" : "✓");

    const needle = query.trim().toLowerCase();
    const filtered = builds.filter(b => {
      if (filter === "active" && !(b.state === "running" || b.state === "queued")) return false;
      if (filter === "failed" && b.state !== "failed") return false;
      if (needle) {
        const hay = `${b.project} ${b.workflow} ${b.branch} ${b.sha} ${b.msg}`.toLowerCase();
        if (!hay.includes(needle)) return false;
      }
      return true;
    });
    const groups = groupBuilds(filtered);
    const toneClass = s.active > 0 ? "" : (s.failed > 0 ? "failed" : "clear");

    if (viewMode === "popover") {
      stage.innerHTML = `
        <div class="popover-shell">
          <div class="pop-header">
            <div>
              <div class="pop-title">BuildBeacon</div>
              <div class="pop-sub ${toneClass}">${headline(s)}</div>
            </div>
            <span class="mono">${s.projects} ${t("kpiProjects")}</span>
          </div>
          <div class="filter-row">
            ${["all", "active", "failed"].map(key => `
              <button class="filter-chip ${filter === key ? "active" : ""}" data-filter="${key}" type="button">
                ${t("filter" + key.charAt(0).toUpperCase() + key.slice(1))}
              </button>
            `).join("")}
          </div>
          <div class="group-list">
            ${groups.map(g => `
              <div>
                <div class="group-head">
                  <span class="proj-head-left">${badgeHTML(g.project, true)}<span>${g.project}</span></span>
                  ${g.activeCount > 0 ? `<span class="active-tag">${g.activeCount} ${t("activeSuffix")}</span>` : ""}
                </div>
                ${g.items.map(renderBuildRow).join("")}
              </div>
            `).join("") || `<div class="mono" style="text-align:center;padding:24px 0;">${t("noMatch")}</div>`}
          </div>
        </div>
      `;
      stage.querySelectorAll("[data-filter]").forEach(btn => {
        btn.addEventListener("click", () => { filter = btn.dataset.filter; render(); });
      });
    } else {
      stage.innerHTML = `
        <div class="kpi-strip">
          <div class="kpi-card"><div class="kpi-num" style="color:var(--running)">${s.running}</div><div class="kpi-label">${t("kpiRunning")}</div></div>
          <div class="kpi-card"><div class="kpi-num" style="color:var(--queued)">${s.queued}</div><div class="kpi-label">${t("kpiQueued")}</div></div>
          <div class="kpi-card"><div class="kpi-num" style="color:${s.failed ? "var(--failed)" : "var(--muted)"}">${s.failed}</div><div class="kpi-label">${t("kpiFailed")}</div></div>
          <div class="kpi-card"><div class="kpi-num" style="color:var(--succeeded)">${s.projects}</div><div class="kpi-label">${t("kpiProjects")}</div></div>
        </div>
        <div class="wallboard-grid">
          ${groups.map(g => `
            <div class="project-card ${g.activeCount > 0 ? "active-card" : ""}">
              <div class="group-head">
                <span class="proj-head-left">${badgeHTML(g.project, false)}<span>${g.project}</span></span>
                ${g.activeCount > 0 ? `<span class="active-tag">${g.activeCount} ${t("activeSuffix")}</span>` : ""}
              </div>
              ${g.items.map(renderBuildRow).join("")}
            </div>
          `).join("") || `<div class="mono" style="grid-column:1/-1;text-align:center;padding:28px 0;">${t("noMatch")}</div>`}
        </div>
      `;
    }
  }

  async function renderCadenceChart() {
    const mount = document.getElementById("cadenceChart");
    if (!mount) return;
    try {
      const res = await fetch("changelog-activity.json");
      if (!res.ok) return;
      const data = await res.json();
      const days = data.days || [];
      if (!days.length) return;
      const W = 840, H = 200, padL = 42, padR = 20, padT = 46, padB = 34;
      const plotW = W - padL - padR, plotH = H - padT - padB;
      const maxBar = Math.max(1, ...days.map(d => d.commits));
      const maxCum = Math.max(1, ...days.map(d => d.cumulative));
      const stepX = plotW / days.length;
      const barW = Math.max(8, Math.min(26, stepX * 0.52));

      const pts = days.map((d, i) => {
        const cx = padL + stepX * (i + 0.5);
        const cy = padT + plotH * (1 - d.cumulative / maxCum);
        return `${cx.toFixed(1)},${cy.toFixed(1)}`;
      }).join(" ");

      const bars = days.map((d, i) => {
        const cx = padL + stepX * (i + 0.5);
        const x = cx - barW / 2;
        const h = d.commits > 0 ? Math.max(6, (d.commits / maxBar) * plotH) : 2;
        const y = padT + plotH - h;
        const fill = d.commits > 0 ? "var(--running)" : "var(--border)";
        const showDate = i === 0 || i === days.length - 1 || d.commits > 0 || i % 3 === 0;
        return `
          <rect x="${x.toFixed(1)}" y="${y.toFixed(1)}" width="${barW.toFixed(1)}" height="${h.toFixed(1)}" rx="4" fill="${fill}" opacity="${d.commits > 0 ? 0.9 : 0.45}">
            <title>${d.date}: ${d.commits} commit(s) · total ${d.cumulative}${d.milestone ? ` (${d.milestone})` : ""}</title>
          </rect>
          ${d.commits > 0 ? `<text x="${cx.toFixed(1)}" y="${(y - 5).toFixed(1)}" text-anchor="middle" fill="var(--text)" font-size="10.5" font-weight="700" font-family="ui-monospace,Menlo,monospace">${d.commits}</text>` : ""}
          ${showDate ? `<text x="${cx.toFixed(1)}" y="${H - 10}" text-anchor="middle" fill="var(--muted)" font-size="10" font-family="ui-monospace,Menlo,monospace">${d.date.slice(5)}</text>` : ""}
        `;
      }).join("");

      mount.innerHTML = `
        <svg viewBox="0 0 ${W} ${H}" role="img" aria-label="Update cadence: ${data.totalCommits} commits across ${data.activeDays} active days">
          <text x="6" y="20" fill="var(--text)" font-size="13.5" font-weight="700">Repository Activity (${data.startDate} → ${data.latestDate})</text>
          <text x="${W - 6}" y="20" text-anchor="end" fill="var(--running)" font-size="12" font-weight="700" font-family="ui-monospace,Menlo,monospace">${data.totalCommits} commits · ${data.activeDays} active day${data.activeDays > 1 ? "s" : ""}</text>
          <line x1="${padL}" y1="${padT + plotH}" x2="${W - padR}" y2="${padT + plotH}" stroke="var(--border)" stroke-width="1"/>
          <polyline fill="none" stroke="var(--succeeded)" stroke-opacity="0.7" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" points="${pts}"/>
          ${bars}
        </svg>
      `;
    } catch (_) {}
  }

  function applyI18n() {
    document.documentElement.lang = lang === "zh" ? "zh-Hans" : "en";
    document.querySelectorAll("[data-i18n]").forEach(el => {
      el.textContent = t(el.dataset.i18n);
    });
    if (searchInput) searchInput.placeholder = t("searchPlaceholder");
    langToggle.textContent = lang === "en" ? "中文" : "EN";
    render();
  }

  document.getElementById("modePopover").addEventListener("click", (e) => {
    viewMode = "popover";
    e.target.classList.add("active");
    document.getElementById("modeWallboard").classList.remove("active");
    render();
  });

  document.getElementById("modeWallboard").addEventListener("click", (e) => {
    viewMode = "wallboard";
    e.target.classList.add("active");
    document.getElementById("modePopover").classList.remove("active");
    render();
  });

  btnDockOnly.addEventListener("click", () => {
    dockOnly = !dockOnly;
    if (dockOnly && viewMode === "popover") {
      viewMode = "wallboard";
      document.getElementById("modeWallboard").classList.add("active");
      document.getElementById("modePopover").classList.remove("active");
    }
    render();
  });

  searchInput.addEventListener("input", (e) => {
    query = e.target.value;
    render();
  });

  document.getElementById("btnTrigger").addEventListener("click", () => {
    const pool = ["Kestrel Notes", "Harbor Weather", "Drift Audio", "Pebble Timer"];
    const project = pool[nextNum % pool.length];
    builds.unshift({
      id: "sim-" + nextNum,
      project,
      workflow: "Archive - iOS & TestFlight",
      num: nextNum++,
      state: "running",
      branch: "main",
      sha: Math.random().toString(16).slice(2, 9),
      msg: "Triggered from interactive simulator",
      elapsed: 1
    });
    render();
  });

  document.getElementById("btnFinish").addEventListener("click", () => {
    const active = builds.find(b => b.state === "running" || b.state === "queued");
    if (active) active.state = "succeeded";
    render();
  });

  document.getElementById("btnFail").addEventListener("click", () => {
    const active = builds.find(b => b.state === "running" || b.state === "queued");
    if (active) active.state = "failed";
    render();
  });

  document.getElementById("btnReset").addEventListener("click", () => {
    builds = initialBuilds();
    filter = "all";
    query = "";
    dockOnly = false;
    searchInput.value = "";
    render();
  });

  langToggle.addEventListener("click", () => {
    lang = lang === "en" ? "zh" : "en";
    applyI18n();
  });

  themeToggle.addEventListener("click", () => {
    const next = document.documentElement.dataset.theme === "dark" ? "light" : "dark";
    document.documentElement.dataset.theme = next;
    themeToggle.textContent = next === "dark" ? "☀︎" : "☾";
  });

  setInterval(() => {
    let changed = false;
    for (const b of builds) {
      if (b.state === "running" || b.state === "queued") {
        b.elapsed += 1;
        changed = true;
      }
    }
    if (changed) render();
  }, 1000);

  applyI18n();
  renderCadenceChart();
})();
