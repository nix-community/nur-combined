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
  const DISTRO_ICONS = {
    ubuntu: '<svg class="distro-icon" viewBox="0 0 24 24" width="15" height="15" aria-hidden="true"><path d="M17.61.455a3.41 3.41 0 0 0-3.41 3.41 3.41 3.41 0 0 0 3.41 3.41 3.41 3.41 0 0 0 3.41-3.41 3.41 3.41 0 0 0-3.41-3.41zM12.92.8C8.923.777 5.137 2.941 3.148 6.451a4.5 4.5 0 0 1 .26-.007 4.92 4.92 0 0 1 2.585.737A8.316 8.316 0 0 1 12.688 3.6 4.944 4.944 0 0 1 13.723.834 11.008 11.008 0 0 0 12.92.8zm9.226 4.994a4.915 4.915 0 0 1-1.918 2.246 8.36 8.36 0 0 1-.273 8.303 4.89 4.89 0 0 1 1.632 2.54 11.156 11.156 0 0 0 .559-13.089zM3.41 7.932A3.41 3.41 0 0 0 0 11.342a3.41 3.41 0 0 0 3.41 3.409 3.41 3.41 0 0 0 3.41-3.41 3.41 3.41 0 0 0-3.41-3.41zm2.027 7.866a4.908 4.908 0 0 1-2.915.358 11.1 11.1 0 0 0 7.991 6.698 11.234 11.234 0 0 0 2.422.249 4.879 4.879 0 0 1-.999-2.85 8.484 8.484 0 0 1-.836-.136 8.304 8.304 0 0 1-5.663-4.32zm11.405.928a3.41 3.41 0 0 0-3.41 3.41 3.41 3.41 0 0 0 3.41 3.41 3.41 3.41 0 0 0 3.41-3.41 3.41 3.41 0 0 0-3.41-3.41z"/></svg>',
    arch: '<svg class="distro-icon" viewBox="0 0 24 24" width="15" height="15" aria-hidden="true"><path d="M11.39.605C10.376 3.092 9.764 4.72 8.635 7.132c.693.734 1.543 1.589 2.923 2.554-1.484-.61-2.496-1.224-3.252-1.86C6.86 10.842 4.596 15.138 0 23.395c3.612-2.085 6.412-3.37 9.021-3.862a6.61 6.61 0 01-.171-1.547l.003-.115c.058-2.315 1.261-4.095 2.687-3.973 1.426.12 2.534 2.096 2.478 4.409a6.52 6.52 0 01-.146 1.243c2.58.505 5.352 1.787 8.914 3.844-.702-1.293-1.33-2.459-1.929-3.57-.943-.73-1.926-1.682-3.933-2.713 1.38.359 2.367.772 3.137 1.234-6.09-11.334-6.582-12.84-8.67-17.74z"/></svg>',
    fedora: '<svg class="distro-icon" viewBox="0 0 24 24" width="15" height="15" aria-hidden="true"><path d="M12.001 0C5.376 0 .008 5.369.004 11.992H.002v9.287h.002A2.726 2.726 0 0 0 2.73 24h9.275c6.626-.004 11.993-5.372 11.993-11.997C23.998 5.375 18.628 0 12 0zm2.431 4.94c2.015 0 3.917 1.543 3.917 3.671 0 .197.001.395-.03.619a1.002 1.002 0 0 1-1.137.893 1.002 1.002 0 0 1-.842-1.175 2.61 2.61 0 0 0 .013-.337c0-1.207-.987-1.672-1.92-1.672-.934 0-1.775.784-1.777 1.672.016 1.027 0 2.046 0 3.07l1.732-.012c1.352-.028 1.368 2.009.016 1.998l-1.748.013c-.004.826.006.677.002 1.093 0 0 .015 1.01-.016 1.776-.209 2.25-2.124 4.046-4.424 4.046-2.438 0-4.448-1.993-4.448-4.437.073-2.515 2.078-4.492 4.603-4.469l1.409-.01v1.996l-1.409.013h-.007c-1.388.04-2.577.984-2.6 2.47a2.438 2.438 0 0 0 2.452 2.439c1.356 0 2.441-.987 2.441-2.437l-.001-7.557c0-.14.005-.252.02-.407.23-1.848 1.883-3.256 3.754-3.256z"/></svg>',
    opensuse: '<svg class="distro-icon" viewBox="0 0 24 24" width="15" height="15" aria-hidden="true"><path d="M10.724 0a12 12 0 0 0-9.448 4.623c1.464.391 2.5.727 2.81.832.005-.19.037-1.893.037-1.893s.004-.04.025-.06c.026-.026.065-.018.065-.018.385.056 8.602 1.274 12.066 3.292.427.25.638.517.902.786.958.99 2.223 5.108 2.359 5.957.005.033-.036.07-.054.083a5.177 5.177 0 0 1-.313.228c-.82.55-2.708 1.872-5.13 1.656-2.176-.193-5.018-1.44-8.445-3.699.336.79.668 1.58 1 2.371.497.258 5.287 2.7 7.651 2.651 1.904-.04 3.941-.968 4.756-1.458 0 0 .179-.108.257-.048.085.066.061.167.041.27-.05.234-.164.66-.242.863l-.065.165c-.093.25-.183.482-.356.625-.48.436-1.246.784-2.446 1.305-1.855.812-4.865 1.328-7.66 1.31-1.001-.022-1.968-.133-2.817-.232-1.743-.197-3.161-.357-4.026.269A12 12 0 0 0 10.724 24a12 12 0 0 0 12-12 12 12 0 0 0-12-12zM13.4 6.963a3.503 3.503 0 0 0-2.521.942 3.498 3.498 0 0 0-1.114 2.449 3.528 3.528 0 0 0 3.39 3.64 3.48 3.48 0 0 0 2.524-.946 3.504 3.504 0 0 0 1.114-2.446 3.527 3.527 0 0 0-3.393-3.64zm-.03 1.035a2.458 2.458 0 0 1 2.368 2.539 2.43 2.43 0 0 1-.774 1.706 2.456 2.456 0 0 1-1.762.659 2.461 2.461 0 0 1-2.364-2.542c.02-.655.3-1.26.777-1.707a2.419 2.419 0 0 1 1.756-.655zm.402 1.23c-.602 0-1.087.325-1.087.727 0 .4.485.725 1.087.725.6 0 1.088-.326 1.088-.725 0-.402-.487-.726-1.088-.726Z"/></svg>',
    gentoo: '<svg class="distro-icon" viewBox="0 0 24 24" width="15" height="15" aria-hidden="true"><path d="M9.94 0a7.31 7.31 0 00-1.26.116c-4.344.795-7.4 4.555-7.661 7.031-.126 1.215.53 2.125.89 2.526.977 1.085 2.924 1.914 4.175 2.601-1.81 1.543-2.64 2.296-3.457 3.154C1.403 16.712.543 18.125.54 19.138c0 .325-.053 1.365.371 2.187.16.309.613 1.338 1.98 2.109.874.494 2.119.675 3.337.501 3.772-.538 8.823-3.737 12.427-6.716 2.297-1.9 3.977-3.739 4.462-4.644.39-.731.434-2.043.207-2.866-.645-2.337-5.887-7.125-10.172-9.051A7.824 7.824 0 009.94 0zm-.008.068a7.4 7.4 0 013.344.755c3.46 1.7 9.308 6.482 9.739 8.886.534 2.972-9.931 11.017-16.297 12.272-2.47.485-4.576.618-5.537-1.99-.832-2.262.783-3.916 3.16-6.09a92.546 92.546 0 012.96-2.576c.065-.069-5.706-2.059-5.89-4.343C1.221 4.634 4.938.3 9.697.076c.08-.004.157-.007.235-.008zm-.112.52a5.647 5.647 0 00-.506.032c-2.337.245-2.785.547-4.903 2.149-.71.537-2.016 1.844-2.35 3.393-.128.59.024 1.1.448 1.458 1.36 1.144 3.639 2.072 5.509 2.97.547.263.185.74-.698 1.505-2.227 1.928-5.24 4.276-5.45 6.066-.099.842.19 1.988 1.213 2.574 1.195.685 3.676.238 5.333-.379 2.422-.902 5.602-2.892 8.127-4.848 2.625-2.034 5.067-4.617 5.188-5.038.148-.517.133-.996-.154-1.546-.448-.862-1.049-1.503-1.694-2.22-1.732-1.825-3.563-3.43-5.754-4.658C12.694 1.242 11.417.564 9.82.588zm1.075 3.623c.546 0 1.176.173 1.853.5 1.688.817 3.422 2.961-.015 4.195-.935.336-3.9-.824-3.81-2.407.09-1.57.854-2.289 1.972-2.288zm.285 1.367c-.317-.002-.575.079-.694.263-.557.861-.303 1.472.212 1.862.192-.457 2.156.043 2.148.472a.32.32 0 00.055-.032c1.704-1.282-.472-2.557-1.72-2.565z"/></svg>',
    nix: '<svg class="distro-icon" viewBox="0 0 24 24" width="15" height="15" aria-hidden="true"><path d="M7.352 1.592l-1.364.002L5.32 2.75l1.557 2.713-3.137-.008-1.32 2.34H14.11l-1.353-2.332-3.192-.006-2.214-3.865zm6.175 0l-2.687.025 5.846 10.127 1.341-2.34-1.59-2.765 2.24-3.85-.683-1.182h-1.336l-1.57 2.705-1.56-2.72zm6.887 4.195l-5.846 10.125 2.696-.008 1.601-2.76 4.453.016.682-1.183-.666-1.157-3.13-.008L21.778 8.1l-1.365-2.313zM9.432 8.086l-2.696.008-1.601 2.76-4.453-.016L0 12.02l.666 1.157 3.13.008-1.575 2.71 1.365 2.315L9.432 8.086zM7.33 12.25l-.006.01-.002-.004-1.342 2.34 1.59 2.765-2.24 3.85.684 1.182H7.35l.004-.006h.001l1.567-2.698 1.558 2.72 2.688-.026-.004-.006h.01L7.33 12.25zm2.55 3.93l1.354 2.332 3.192.006 2.215 3.865 1.363-.002.668-1.156-1.557-2.713 3.137.008 1.32-2.34H9.881Z"/></svg>',
  };
  const distroTabs = document.getElementById('distroTabs');
  const depsCode = document.getElementById('depsCode');
  const buildStep = document.getElementById('buildStep');

  Object.entries(DISTROS).forEach(([key, info], idx) => {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = `tab${idx === 0 ? ' active' : ''}`;
    btn.dataset.distro = key;
    btn.innerHTML = `${DISTRO_ICONS[key] || ''}<span>${esc(info.label)}</span>`;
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
