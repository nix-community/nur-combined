// Spotlight site: launcher preview, screenshot stage, filters, command search

const SIM_DATA = {
  calc: {
    query: '10 km to mi',
    rows: [
      { icon: 'convert', title: '6.21371 mi', desc: '10 km → miles · Enter copies the result', tag: 'Units' },
      { icon: 'calc', title: 'Calculator and percentages', desc: 'Try 25 * 48, sqrt(256), sin(pi/2), 100 USD to EUR', tag: 'Math' },
      { icon: 'globe', title: 'Daily currency rates (Frankfurter)', desc: 'Only currency codes are sent · amounts stay local', tag: 'Currency' },
    ],
  },
  vault: {
    query: 'clip vault',
    rows: [
      { icon: 'lock', title: 'PROD_STRIPE_KEY=sk_live_••••••••8a9f', desc: 'Argon2id + XChaCha20-Poly1305 · expires in 54m', tag: 'Encrypted' },
      { icon: 'image', title: 'architecture-diagram-v2.png (412 KiB)', desc: 'Encrypted image pin · ready in the Paste Queue', tag: '41m left' },
      { icon: 'clipboard', title: 'Start Paste Queue (3 pins)', desc: 'Press Ctrl+V repeatedly · no plaintext temp files', tag: 'Queue' },
    ],
  },
  workflow: {
    query: 'workflow run snap-translate',
    rows: [
      { icon: 'workflow', title: 'Screenshot → OCR → Translate → Save Note', desc: 'Compiled .wasm · 0 host imports · 10k fuel budget', tag: 'WASM' },
      { icon: 'blocks', title: 'Workflow builder', desc: 'Chain 1–12 typed actions visually, then save and run', tag: 'Builder' },
      { icon: 'box', title: 'Extension store', desc: 'Install SHA-256 verified community WASM plugins', tag: 'Store' },
    ],
  },
  ai: {
    query: 'ai ask what should I work on next?',
    rows: [
      { icon: 'chip', title: 'Ask local Ollama (127.0.0.1 · NO_CLOUD=1)', desc: 'Context: project spotlight, 4 open windows, 3 todos', tag: 'Local only' },
      { icon: 'note', title: 'ai summarize clipboard', desc: 'Summarizes clipboard text through local Ollama', tag: 'Summary' },
      { icon: 'eye', title: 'Review the exact context snapshot', desc: 'Nothing is sent until you press Send locally', tag: 'Privacy' },
    ],
  },
  git: {
    query: 'git status',
    rows: [
      { icon: 'git', title: 'spotlight (main) — 4 changes', desc: '~/Projects/spotlight · 2 modified, 1 staged, 1 untracked', tag: 'Dirty repo' },
      { icon: 'box', title: 'docker logs nginx-proxy', desc: 'Tail the last 200 lines and keep streaming', tag: 'Container' },
      { icon: 'globe', title: 'get https://api.github.com/user', desc: 'HTTP Scratch REST client · formatted JSON', tag: 'HTTP' },
    ],
  },
  pomodoro: {
    query: 'pomodoro 25m',
    rows: [
      { icon: 'clock', title: 'Start a 25 minute Pomodoro', desc: 'Keeps the screen awake · survives restarts', tag: 'Focus' },
      { icon: 'clock', title: 'timer 5m  ·  alarm 7:30 am', desc: 'Persistent local timers and alarms', tag: 'Reminder' },
      { icon: 'layout', title: 'layout restore work', desc: 'Restores saved KWin window positions across monitors', tag: 'KDE layout' },
    ],
  },
  palette: {
    query: 'palette ~/Pictures/aurora-wallpaper.png',
    rows: [
      { icon: 'palette', title: '#62A0EA · #1E2436 · #38BDF8 · #A78BFA · #34D399', desc: '5 dominant colors, extracted locally · click to copy', tag: 'Palette' },
      { icon: 'image', title: 'compress image 50%  ·  resize 1080p', desc: 'Writes a quality-50 WebP and keeps the original', tag: 'Image' },
      { icon: 'music', title: 'music · pause · next track · play lofi', desc: 'MPRIS player control over the session D-Bus', tag: 'Music' },
    ],
  },
  event: {
    query: 'add event Dinner on July 13 2027 at 6pm',
    rows: [
      { icon: 'calendar', title: 'Dinner — Jul 13, 2027 at 18:00 (60m)', desc: 'Review, then save to GNOME/Evolution or local iCal', tag: 'Calendar' },
      { icon: 'clock', title: 'meet in 2h  ·  meet in 30m for 45m', desc: 'Finds free slots from cached Akonadi calendars', tag: 'Free/busy' },
      { icon: 'book', title: 'Built-in guide, 103 topics (F1)', desc: 'Searchable walkthroughs, shortcuts and examples', tag: 'Guide' },
    ],
  },
};

// Pages in language folders share this script, so image paths start from it.
const ASSETS = new URL('.', document.currentScript.src).href;

const SCREENSHOTS = [
  {
    id: 'launcher',
    tab: tr('Main Launcher'),
    badge: tr('Real GTK 4 capture'),
    img: ASSETS + 'images/spotlight.png',
    title: tr('Main launcher'),
    desc: tr('Apps and commands stay front and center, while Search File and Recent stay pinned neatly below the search box. Arrow keys move the selection; the accent marks the active row.'),
    bullets: [
      tr('Fuzzy app ranking with favorites (Ctrl+F) and usage memory'),
      tr('Persistent Tab / Ctrl+K actions hint in the footer'),
      tr('Native Rust + GTK 4 drawing, no Electron runtime'),
    ],
    cmds: ['Meta+Space', 'Tab / Ctrl+K', 'F1 Guide', 'Ctrl+, Settings'],
  },
  {
    id: 'files',
    tab: tr('File Search'),
    badge: tr('Real GTK 4 capture'),
    img: ASSETS + 'images/spotlight-files.png',
    title: tr('Dedicated File Search & Quick Actions'),
    desc: tr('Search File carries over text already typed in main search and indexes up to 25,000 home files lazily in a background thread with image thumbnails and ~/.spotlightignore support.'),
    bullets: [
      tr('Press Tab on any file for Reveal in Dolphin, Copy Path, Open With, Info, or Trash'),
      tr('Stream inside-file matches with ripgrep (rg rust, in: notes keyword)'),
      tr('Recent view reads real XDG recently-used.xbel and KDE RecentDocuments'),
    ],
    cmds: ['Search File', 'Recent', 'rg rust', 'in: notes TODO'],
  },
  {
    id: 'vault',
    tab: tr('Clipboard Vault'),
    badge: tr('Argon2id + XChaCha20-Poly1305'),
    img: ASSETS + 'images/spotlight-vault.png',
    title: tr('Secure Clipboard Vault & Paste Queue'),
    desc: tr('Protect sensitive clipboard text and PNG images with a master password, automatic 1-hour pin expiry, sensitive clipboard metadata, and an ordered Paste Queue.'),
    bullets: [
      tr('Authenticated encryption on disk (mode 0600) with zeroized in-memory keys'),
      tr('Copied pins carry sensitive hints and auto-clear after 30 seconds'),
      tr('Paste Queue streams over an in-memory pipe — zero plaintext temp files'),
    ],
    cmds: ['vault', 'clip pinned', 'clip images', 'clip queue'],
  },
  {
    id: 'workflow',
    tab: tr('WASM Workflows'),
    badge: tr('Visual No-Code Builder'),
    img: ASSETS + 'images/spotlight-workflow.png',
    title: tr('Visual No-Code WASM Workflow Builder'),
    desc: tr('Chain 1–12 typed actions visually — like Screenshot → OCR → Translate Locally → Save Note — and compile them into real, import-free binary WebAssembly modules.'),
    bullets: [
      tr('8 built-in actions: Input, Clipboard, Screenshot, OCR, Translate, Summarize, Note, Copy'),
      tr('Runs inside the Wasmi sandbox with 0 host imports and a 10,000-fuel budget'),
      tr('Reuse any saved chain with workflow run <name>'),
    ],
    cmds: ['workflow', 'workflow new', 'workflow run', 'store'],
  },
  {
    id: 'ai',
    tab: tr('Local AI'),
    badge: tr('100% Loopback Ollama'),
    img: ASSETS + 'images/spotlight-ai.png',
    title: tr('Context-aware local AI'),
    desc: tr('Ask questions about your active project, open KDE windows, and todos.md using verified local-only Ollama — with an exact context preview before anything is sent.'),
    bullets: [
      tr('Requires OLLAMA_NO_CLOUD=1 on 127.0.0.1 and refuses redirects or cloud endpoints'),
      tr('Toggle Project, Open Windows, and todos.md sources individually'),
      tr('Explicit Send locally, Copy Answer, and Save Answer as Note buttons'),
    ],
    cmds: ['ai ask ...', 'ai summarize clipboard', 'ai models', 'project ~/Projects/app'],
  },
  {
    id: 'dev',
    tab: tr('Dev & Git/Docker'),
    badge: tr('Developer tools'),
    img: ASSETS + 'images/spotlight-dev.png',
    title: tr('Git Dashboard, Docker Logs & HTTP Scratch'),
    desc: tr('Jump into VS Code/JetBrains projects, inspect all dirty Git repos under ~/Projects, tail live Docker/Podman logs, test REST APIs, and diff .env files without leaving the keyboard.'),
    bullets: [
      tr('git status lists all dirty repos with branch and change counts'),
      tr('docker logs nginx streams live stdout/stderr; docker exec opens an interactive shell'),
      tr('get https://... opens an in-memory REST client with pretty-printed JSON'),
    ],
    cmds: ['git status', 'docker logs nginx', 'get https://...', 'dotenv diff'],
  },
  {
    id: 'media',
    tab: tr('Media & Image/PDF'),
    badge: tr('Local File Toolkit'),
    img: ASSETS + 'images/spotlight-media.png',
    title: tr('Screenshot, Image, PDF & Music Toolkit'),
    desc: tr('Extract 5-color palettes, compress images to WebP, resize to 1080p, extract PDF text, run Tesseract OCR, decode QR codes, and control MPRIS music players over D-Bus.'),
    bullets: [
      tr('Screenshot capture immediately offers Copy, OCR, QR Decode, Compress, Pin & Save'),
      tr('All image conversions preserve original files and pick unused sibling filenames'),
      tr('Direct MPRIS controls: music, pause, next track, and play lofi'),
    ],
    cmds: ['palette', 'compress image 50%', 'pdf text', 'music'],
  },
  {
    id: 'desktop',
    tab: tr('Calendar & KDE'),
    badge: tr('Plasma + Wayland Native'),
    img: ASSETS + 'images/spotlight-desktop.png',
    title: tr('Natural Calendar Events, Pomodoro & KDE Layouts'),
    desc: tr('Create GNOME/Evolution or local calendar events by typing natural text, launch Pomodoro sessions with auto-Caffeinate, and save/restore full KDE KWin window layouts.'),
    bullets: [
      tr('Type add event Dinner on July 13 at 6pm and review before saving'),
      tr('pomodoro 25m automatically keeps your screen awake and survives restarts'),
      tr('layout save work / layout work arranges open apps across connected monitors'),
    ],
    cmds: ['add event ...', 'pomodoro 25m', 'layout save work', 'color picker'],
  },
];

const COMMANDS = [
  { cmd: 'firefox / vscode', desc: tr('Fuzzy-launch any installed Linux app'), cat: tr('Everyday') },
  { cmd: 'Search File', desc: tr('Search home files & folders with thumbnails + Tab actions'), cat: tr('Everyday') },
  { cmd: 'rg rust / in: notes TODO', desc: tr('Stream ripgrep content matches with inline preview'), cat: tr('Everyday') },
  { cmd: '25 * 48 / 10 km to mi', desc: tr('Instant calculator & offline unit conversion'), cat: tr('Everyday') },
  { cmd: '100 USD to EUR', desc: tr('Daily currency conversion via Frankfurter'), cat: tr('Everyday') },
  { cmd: 'define serendipity', desc: tr('English dictionary definitions & examples'), cat: tr('Everyday') },
  { cmd: 'translate en es cat', desc: tr('Offline local dictd / FreeDict translation'), cat: tr('Everyday') },
  { cmd: 'tldr tar / cheat curl', desc: tr('Copyable command cheat sheets inline'), cat: tr('Everyday') },
  { cmd: 'note call Alex', desc: tr('Quick note capture (auto-connects Obsidian vault)'), cat: tr('Everyday') },
  { cmd: 'todo add buy milk', desc: tr('Append Markdown checkbox to todos.md'), cat: tr('Everyday') },
  { cmd: 'vault / clip pinned', desc: tr('Argon2id + XChaCha20-Poly1305 encrypted clipboard vault'), cat: tr('Security') },
  { cmd: 'clip queue', desc: tr('Ordered text & PNG paste queue over in-memory pipe'), cat: tr('Security') },
  { cmd: 'pass github', desc: tr('Copy passwords via rbw or KeePassXC (30s auto-clear)'), cat: tr('Security') },
  { cmd: 'encrypt file / checksum file', desc: tr('Local GPG encryption, SHA-256 checksum & shredder'), cat: tr('Security') },
  { cmd: 'workflow / workflow new', desc: tr('Visual no-code WASM workflow builder & runner'), cat: tr('AI') },
  { cmd: 'ai ask ...', desc: tr('Context-aware local Ollama AI with exact preview'), cat: tr('AI') },
  { cmd: 'ai summarize clipboard', desc: tr('Summarize clipboard text locally (OLLAMA_NO_CLOUD=1)'), cat: tr('AI') },
  { cmd: 'code myproject', desc: tr('Reopen recent VS Code / VSCodium / JetBrains projects'), cat: tr('Dev') },
  { cmd: 'git status', desc: tr('Dashboard of all dirty Git repos under ~/Projects'), cat: tr('Dev') },
  { cmd: 'docker logs nginx', desc: tr('Live-tail Docker/Podman logs inside Spotlight'), cat: tr('Dev') },
  { cmd: 'docker exec nginx', desc: tr('Open interactive container shell in terminal'), cat: tr('Dev') },
  { cmd: 'get https://api.github.com/user', desc: tr('In-memory HTTP Scratch REST client with pretty JSON'), cat: tr('Dev') },
  { cmd: 'dotenv diff', desc: tr('Compare .env against .env.example safely'), cat: tr('Dev') },
  { cmd: 'ssh myserver', desc: tr('Search ~/.ssh/config aliases & launch in Konsole'), cat: tr('Dev') },
  { cmd: 'gh pr list / gh issue bug', desc: tr('Search open GitHub PRs & issues for current project'), cat: tr('Dev') },
  { cmd: 'uuid / hash / base64 / qr', desc: tr('Offline text, checksum, JSON, case & QR generators'), cat: tr('Dev') },
  { cmd: 'screenshot / ocr', desc: tr('Desktop portal capture with OCR, QR, Compress & Pin'), cat: tr('Media') },
  { cmd: 'compress image 50%', desc: tr('Save quality-50 WebP (keeps original)'), cat: tr('Media') },
  { cmd: 'palette / pdf text', desc: tr('Extract 5 dominant colors or PDF text locally'), cat: tr('Media') },
  { cmd: 'music / pause / next track', desc: tr('Direct MPRIS media player controls over D-Bus'), cat: tr('Desktop') },
  { cmd: 'history / bookmark / tabs', desc: tr('Search local Firefox, Chrome, Chromium & Brave data'), cat: tr('Desktop') },
  { cmd: 'add event Dinner on July 13 at 6pm', desc: tr('Create GNOME/Evolution or local calendar event'), cat: tr('Desktop') },
  { cmd: 'pomodoro 25m / keep awake', desc: tr('Focus timer with automatic Caffeinate'), cat: tr('Desktop') },
  { cmd: 'layout save work / layout work', desc: tr('Save & restore KDE KWin window positions'), cat: tr('Desktop') },
  { cmd: 'color picker / measure', desc: tr('Wayland eyedropper (HEX/RGB/HSL) & pixel ruler'), cat: tr('Desktop') },
  { cmd: 'wifi / bluetooth / dnd / dark mode', desc: tr('Instant KDE desktop & audio controls'), cat: tr('Desktop') },
];

const DISTROS = {
  ubuntu: {
    label: 'Ubuntu / Mint / Debian',
    deps: `sudo apt update\nsudo apt install build-essential git curl ca-certificates pkg-config libgtk-4-dev libsqlite3-dev`,
  },
  arch: {
    label: 'Arch / EndeavourOS / Manjaro',
    deps: `sudo pacman -Syu --needed base-devel git curl ca-certificates pkgconf gtk4 sqlite`,
  },
  fedora: {
    label: 'Fedora Workstation / KDE',
    deps: `sudo dnf install gcc git curl ca-certificates pkgconf-pkg-config gtk4-devel sqlite-devel`,
  },
  opensuse: {
    label: 'openSUSE Tumbleweed',
    deps: `sudo zypper refresh\nsudo zypper install gcc git curl ca-certificates pkgconf-pkg-config gtk4-devel sqlite3-devel`,
  },
  gentoo: {
    label: 'Gentoo',
    deps: `sudo emerge --ask --noreplace dev-vcs/git net-misc/curl app-misc/ca-certificates virtual/pkgconfig gui-libs/gtk:4 dev-db/sqlite dev-lang/rust-bin`,
  },
  nix: {
    label: 'Nix / NixOS',
    deps: `nix profile install github:danny19862025/spotlight`,
  },
};

const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const icon = (name) => `<svg class="i" aria-hidden="true"><use href="#i-${name}"/></svg>`;

document.documentElement.classList.add('js');

document.addEventListener('DOMContentLoaded', () => {
  const reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  // Reveal on scroll (opacity + short rise). Everything shows immediately if IO is missing or motion is reduced.
  const reveal = (el) => el.classList.add('is-visible');
  const revealObserver = 'IntersectionObserver' in window && !reduceMotion
    ? new IntersectionObserver((entries) => {
        entries.forEach((entry) => {
          if (entry.isIntersecting) {
            reveal(entry.target);
            revealObserver.unobserve(entry.target);
          }
        });
      }, { rootMargin: '0px 0px -6% 0px' })
    : null;
  const watch = (el) => (revealObserver ? revealObserver.observe(el) : reveal(el));
  document.querySelectorAll('.reveal').forEach(watch);

  // Fallback: anything at or above the viewport bottom is shown, even if the observer skipped it (fast scroll, anchor jumps).
  let revealQueued = false;
  const revealPassed = () => {
    revealQueued = false;
    const limit = window.innerHeight;
    document.querySelectorAll('.reveal:not(.is-visible)').forEach((el) => {
      if (el.getBoundingClientRect().top < limit) {
        reveal(el);
        revealObserver?.unobserve(el);
      }
    });
  };
  window.addEventListener('scroll', () => {
    if (!revealQueued) { revealQueued = true; requestAnimationFrame(revealPassed); }
  }, { passive: true });
  window.addEventListener('load', revealPassed);

  // Launcher preview
  const simInput = document.getElementById('simInput');
  const simResults = document.getElementById('simResults');
  const simChips = document.querySelectorAll('.sim-chip');

  const rowHTML = (r) => `
    <div class="sim-row">
      <div class="sim-row-left">
        <span class="sim-icon">${icon(r.icon)}</span>
        <div>
          <div class="sim-title">${esc(r.title)}</div>
          <div class="sim-desc">${esc(r.desc)}</div>
        </div>
      </div>
      <span class="sim-tag">${esc(r.tag)}</span>
    </div>`;

  const setActiveChip = (key) => simChips.forEach((c) => c.classList.toggle('active', c.dataset.sim === key));

  function renderSim(key, setQuery = true) {
    const data = SIM_DATA[key] || SIM_DATA.calc;
    if (setQuery) simInput.value = data.query;
    setActiveChip(key);
    simResults.innerHTML = data.rows.map(rowHTML).join('');
  }

  simChips.forEach((chip) => chip.addEventListener('click', () => renderSim(chip.dataset.sim)));

  simInput.addEventListener('input', () => {
    const q = simInput.value.trim().toLowerCase();
    if (!q) return renderSim('vault', false);
    const key = Object.keys(SIM_DATA).find((k) => q.includes(k) || SIM_DATA[k].query.toLowerCase().includes(q));
    if (key) return renderSim(key, false);
    setActiveChip(null);
    const matches = COMMANDS.filter((c) => c.cmd.toLowerCase().includes(q) || c.desc.toLowerCase().includes(q)).slice(0, 3);
    simResults.innerHTML = matches.length
      ? matches.map((c) => rowHTML({ icon: 'terminal', title: c.cmd, desc: c.desc, tag: c.cat })).join('')
      : rowHTML({ icon: 'search', title: `Search the web for “${simInput.value.trim()}”`, desc: 'Ctrl+Enter opens it in your default browser', tag: 'Web' });
  });
  renderSim('vault');

  // Screenshot stage, gallery and lightbox
  let activeShot = 0;
  const stageTabs = document.getElementById('stageTabs');
  const stageFrame = document.getElementById('stageFrame');
  const stageImg = document.getElementById('stageImg');
  const stageBadge = document.getElementById('stageBadge');
  const stageTitle = document.getElementById('stageTitle');
  const stageDesc = document.getElementById('stageDesc');
  const stageBullets = document.getElementById('stageBullets');
  const stageCmds = document.getElementById('stageCmds');
  const galleryGrid = document.getElementById('galleryGrid');

  SCREENSHOTS.forEach((shot, idx) => {
    const tab = document.createElement('button');
    tab.type = 'button';
    tab.className = `tab${idx === 0 ? ' active' : ''}`;
    tab.setAttribute('role', 'tab');
    tab.textContent = shot.tab;
    tab.addEventListener('click', () => selectShot(idx));
    stageTabs.appendChild(tab);

    const card = document.createElement('button');
    card.type = 'button';
    card.className = 'gallery-card reveal';
    card.innerHTML = `
      <img src="${shot.img}" alt="${esc(shot.title)}" loading="lazy" width="760" height="530" />
      <div class="gallery-card-title">${esc(shot.tab)}</div>
      <div class="gallery-card-sub">${esc(shot.badge)}</div>`;
    card.addEventListener('click', () => { selectShot(idx); openLightbox(idx); });
    galleryGrid.appendChild(card);
    watch(card);
  });

  function selectShot(idx) {
    activeShot = idx;
    const shot = SCREENSHOTS[idx];
    stageTabs.querySelectorAll('.tab').forEach((b, i) => {
      b.classList.toggle('active', i === idx);
      b.setAttribute('aria-selected', String(i === idx));
    });
    stageFrame.classList.remove('switching');
    void stageFrame.offsetWidth;
    stageImg.src = shot.img;
    stageImg.alt = shot.title;
    stageFrame.classList.add('switching');
    stageBadge.textContent = shot.badge;
    stageTitle.textContent = shot.title;
    stageDesc.textContent = shot.desc;
    stageBullets.innerHTML = shot.bullets.map((b) => `<li>${esc(b)}</li>`).join('');
    stageCmds.innerHTML = shot.cmds.map((c) => `<span class="cmd-pill">${esc(c)}</span>`).join('');
  }
  selectShot(0);

  const lightbox = document.getElementById('lightbox');
  const lightboxImg = document.getElementById('lightboxImg');
  const lightboxCaption = document.getElementById('lightboxCaption');
  const closeBtn = document.getElementById('lbClose');
  let lastFocus = null;

  function openLightbox(idx) {
    activeShot = (idx + SCREENSHOTS.length) % SCREENSHOTS.length;
    const shot = SCREENSHOTS[activeShot];
    lightboxImg.src = shot.img;
    lightboxImg.alt = shot.title;
    lightboxCaption.textContent = `${shot.title} — ${shot.badge}`;
    if (!lightbox.classList.contains('open')) {
      lastFocus = document.activeElement;
      lightbox.classList.add('open');
      closeBtn.focus();
    }
  }
  function closeLightbox() {
    lightbox.classList.remove('open');
    lastFocus?.focus?.();
  }

  stageFrame.addEventListener('click', () => openLightbox(activeShot));
  closeBtn.addEventListener('click', closeLightbox);
  document.getElementById('lbPrev').addEventListener('click', () => openLightbox(activeShot - 1));
  document.getElementById('lbNext').addEventListener('click', () => openLightbox(activeShot + 1));
  lightbox.addEventListener('click', (e) => { if (e.target === lightbox) closeLightbox(); });
  window.addEventListener('keydown', (e) => {
    if (!lightbox.classList.contains('open')) return;
    if (e.key === 'Escape') closeLightbox();
    if (e.key === 'ArrowLeft') openLightbox(activeShot - 1);
    if (e.key === 'ArrowRight') openLightbox(activeShot + 1);
  });

  // Feature filters
  const featureFilters = document.querySelectorAll('#featureFilters .tab');
  const features = document.querySelectorAll('.feature');
  featureFilters.forEach((btn) => {
    btn.addEventListener('click', () => {
      const cat = btn.dataset.cat;
      featureFilters.forEach((b) => b.classList.toggle('active', b === btn));
      features.forEach((f) => {
        const show = cat === 'all' || f.dataset.cat === cat;
        f.classList.toggle('hidden', !show);
        if (show) reveal(f);
      });
    });
  });

  // Command search
  const cheatGrid = document.getElementById('cheatGrid');
  const cheatSearch = document.getElementById('cheatSearch');
  const toast = document.getElementById('toast');
  let toastTimer = null;

  function showToast(msg) {
    toast.textContent = msg;
    toast.classList.add('show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => toast.classList.remove('show'), 2000);
  }

  function renderCommands(filter = '') {
    const q = filter.trim().toLowerCase();
    const list = COMMANDS.filter(
      (c) => !q || c.cmd.toLowerCase().includes(q) || c.desc.toLowerCase().includes(q) || c.cat.toLowerCase().includes(q)
    );
    cheatGrid.innerHTML = list.length
      ? list.map((c) => `
        <button type="button" class="cheat-item" data-copy="${esc(c.cmd.split('/')[0].trim())}">
          <span class="cheat-cmd">${esc(c.cmd)}</span>
          <span class="cheat-desc">${esc(c.desc)}</span>
        </button>`).join('')
      : `<div class="cheat-empty">${tr('No command matches “{text}”.').replace('{text}', esc(filter.trim()))}</div>`;
  }
  cheatGrid.addEventListener('click', (e) => {
    const item = e.target.closest('.cheat-item');
    if (!item) return;
    navigator.clipboard?.writeText(item.dataset.copy).catch(() => {});
    showToast(tr('Copied {text}').replace('{text}', item.dataset.copy));
  });
  renderCommands();
  cheatSearch.addEventListener('input', () => renderCommands(cheatSearch.value));

  // Distro tabs and copy buttons
  const distroTabs = document.getElementById('distroTabs');
  const depsCode = document.getElementById('depsCode');
  const buildStep = document.getElementById('buildStep');

  Object.entries(DISTROS).forEach(([key, info], idx) => {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = `tab${idx === 0 ? ' active' : ''}`;
    btn.textContent = info.label;
    btn.addEventListener('click', () => {
      distroTabs.querySelectorAll('.tab').forEach((b) => b.classList.toggle('active', b === btn));
      depsCode.textContent = info.deps;
      buildStep.hidden = key === 'nix';
    });
    distroTabs.appendChild(btn);
  });
  depsCode.textContent = DISTROS.ubuntu.deps;

  document.querySelectorAll('.copy-btn').forEach((btn) => {
    btn.addEventListener('click', () => {
      const target = document.getElementById(btn.dataset.target);
      if (!target) return;
      navigator.clipboard?.writeText(target.textContent.trim()).catch(() => {});
      btn.textContent = tr('Copied');
      showToast(tr('Command copied'));
      setTimeout(() => (btn.textContent = tr('Copy')), 1600);
    });
  });
});
