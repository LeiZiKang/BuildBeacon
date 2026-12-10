(() => {
  const copy = {
    en: {
      navDemo: "Live Demo",
      navFeatures: "Features",
      navSetup: "Setup",
      eyebrow: "OPEN-SOURCE MACOS MONITOR FOR XCODE CLOUD",
      heroTitle: "Know how many Xcode Cloud builds are running — at a glance.",
      heroSub: "One native macOS menu bar badge and secondary-screen Wallboard covering every app in your Apple Developer team. 100% local, read-only Keychain key, zero backend, MIT licensed.",
      ctaGithub: "View on GitHub",
      ctaSetup: "2-Minute Setup",
      trustSwift: "Pure SwiftUI · macOS 15+",
      trustLocal: "Keychain-Only Credentials",
      trustZero: "Zero Telemetry or Backend",
      modePopover: "Menu Bar Popover",
      modeWallboard: "Wallboard Window",
      simTrigger: "+ Trigger Build",
      simFinish: "✓ Finish Next",
      simFail: "! Simulate Fail",
      simReset: "Reset",
      featuresHeading: "Built for multi-project Apple developers",
      feat1Title: "One Badge, Every Project",
      feat1Body: "Stop clicking between apps in App Store Connect. A single read-only API key automatically discovers every Xcode Cloud product in your team.",
      feat2Title: "Menu Bar + Side-Screen Wallboard",
      feat2Body: "Keep the live counter in your menu bar during focus time, or pop out the multi-column Wallboard onto a secondary monitor.",
      feat3Title: "Zero-Config GitHub CLI Mode",
      feat3Body: "Don't want to create an API key right away? BuildBeacon can read Xcode Cloud check-runs directly through your local authenticated gh CLI.",
      feat4Title: "100% Local & Auditable",
      feat4Body: "ES256 JWTs are signed locally with Apple CryptoKit from macOS Keychain. No analytics, no relay server, no third-party packages.",
      feat5Title: "Wake Up Your Coding Agent",
      feat5Body: "Run buildbeacon wait --commit <sha> in any agent's background task or register a targeted webhook. Only the agent owning that build wakes up on completion — with zero API key exposure.",
      setupHeading: "Quick Start",
      step1Title: "Build & Run Locally",
      step1Note: "Press ⌘R on the BuildBeacon macOS scheme (macOS 15+, Xcode 16+).",
      step2Title: "Connect Your Builds",
      step2Body: "Option A (Recommended): Create a read-only Developer API key in App Store Connect › Users and Access › Integrations, then drop the .p8 file into BuildBeacon Settings.",
      step2Alt: "Option B (Instant): Leave GitHub CLI fallback enabled if you are signed into gh auth status.",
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
      allClear: "All clear across all projects"
    },
    zh: {
      navDemo: "交互演示",
      navFeatures: "核心特性",
      navSetup: "快速上手",
      eyebrow: "开源 MACOS XCODE CLOUD 多项目监控仪",
      heroTitle: "一眼看清有几个 Xcode Cloud 正在跑。",
      heroSub: "常驻 macOS 菜单栏的实时数字角标 + 可放副屏的多项目 Wallboard 大屏。一把只读 Key 覆盖团队下全部 App，100% 本机 Keychain 运行、零后端、MIT 开源。",
      ctaGithub: "查看 GitHub 仓库",
      ctaSetup: "2 分钟配置",
      trustSwift: "纯 SwiftUI · macOS 15+",
      trustLocal: "私钥仅存本机 Keychain",
      trustZero: "零追踪 · 零服务器",
      modePopover: "菜单栏弹窗",
      modeWallboard: "副屏 Wallboard",
      simTrigger: "+ 触发新构建",
      simFinish: "✓ 完成下一个",
      simFail: "! 模拟失败",
      simReset: "重置演示",
      featuresHeading: "为同时开发多个 Apple 项目的开发者打造",
      feat1Title: "一个角标，覆盖全部项目",
      feat1Body: "告别在 App Store Connect 网页端反复切换 App。一把只读 API Key 自动发现你开发者团队里的全部 Xcode Cloud 产品。",
      feat2Title: "菜单栏 + 副屏监控大屏",
      feat2Body: "专注写代码时抬头看菜单栏数字角标；需要盯多路发布时，一键弹出自适应多列 Wallboard 拖到副屏常驻。",
      feat3Title: "零配置 GitHub CLI 模式",
      feat3Body: "不想先建 API Key？BuildBeacon 支持直接通过本机已登录的 gh CLI 读取各仓库的 Xcode Cloud Check Runs，开箱即用。",
      feat4Title: "100% 本机可审计",
      feat4Body: "使用苹果原生 CryptoKit 在本机签发 ES256 JWT，零第三方依赖、零中转服务器、零埋点上报。",
      feat5Title: "精准唤醒负责该构建的 AI Agent",
      feat5Body: "Agent 推完代码后在后台运行 buildbeacon wait --commit <sha> 或登记定向 Webhook；构建跑完瞬间只唤醒负责该 commit 的 Agent，全程零 Token 轮询、零私钥暴露。",
      setupHeading: "快速开始",
      step1Title: "拉取并本地运行",
      step1Note: "在 Xcode 中选中 BuildBeacon（macOS 15+）直接 ⌘R 运行。",
      step2Title: "接入构建数据",
      step2Body: "方式 A（推荐）：在 App Store Connect › 用户和访问 › 集成 中创建只读 Developer API Key，把 .p8 文件拖进 BuildBeacon 设置页即可。",
      step2Alt: "方式 B（免配置）：保持 GitHub CLI 回退开启，自动使用本机 gh auth 登录态扫描近期仓库。",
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
      allClear: "全部项目均已绿灯"
    }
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
  let viewMode = "popover";
  let filter = "all";
  let builds = initialBuilds();
  let nextNum = 43;

  const stage = document.getElementById("demoStage");
  const menubarPill = document.getElementById("menubarPill");
  const menubarCount = document.getElementById("menubarCount");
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
    menubarPill.className = "beacon-pill " + (s.active > 0 ? "active" : s.failed > 0 ? "failed" : "clear");
    menubarCount.textContent = s.active > 0 ? String(s.active) : (s.failed > 0 ? "!" : "✓");

    const filtered = builds.filter(b => {
      if (filter === "active") return b.state === "running" || b.state === "queued";
      if (filter === "failed") return b.state === "failed";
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
                  <span>${g.project}</span>
                  ${g.activeCount > 0 ? `<span class="active-tag">${g.activeCount} ${t("activeSuffix")}</span>` : ""}
                </div>
                ${g.items.map(renderBuildRow).join("")}
              </div>
            `).join("") || `<div class="mono" style="text-align:center;padding:24px 0;">—</div>`}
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
                <span>${g.project}</span>
                ${g.activeCount > 0 ? `<span class="active-tag">${g.activeCount} ${t("activeSuffix")}</span>` : ""}
              </div>
              ${g.items.map(renderBuildRow).join("")}
            </div>
          `).join("")}
        </div>
      `;
    }
  }

  function applyI18n() {
    document.documentElement.lang = lang === "zh" ? "zh-Hans" : "en";
    document.querySelectorAll("[data-i18n]").forEach(el => {
      el.textContent = t(el.dataset.i18n);
    });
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
})();
