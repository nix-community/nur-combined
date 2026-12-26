package modot

import "strings"


desktop: wallpaper: {
	dir:     "\(runtime.dotfiles_root)/assets/wallpapers"
	default: "wall.jpg"
}

hosts: {
	riverwood: {
		ips:  ["100.82.35.120", "192.168.69.2"]
		port: 22
	}
	whiterun: {
		ips:  ["100.85.38.19", "192.168.69.1"]
		mac:  "a8:a1:59:9c:ab:32"
		port: 22
	}
	ravenrock: {
		ips:  ["100.122.87.59"]
		port: 22
	}
	phone: {
		ips:  ["100.76.88.29", "192.168.69.4"]
		port: 22
	}
}


drivers: {
	"github.com/lewtec/modot/internal/driver/terminal.Driver": {
		"terminal_kitty": 70
	}
	"github.com/lewtec/modot/internal/driver/dialog.Chooser": {
		rofi:     100
		terminal: 50
	}}


lazy_tools: {
	microsandbox: {
		ref: "github:superradcompany/microsandbox"
		bins: ["msb"]
		global: true
	}
	codex: {
		ref: "github:openai/codex"
		bins: ["codex"]
		global: true
	}
	bun: {
		ref: "github:oven-sh/bun"
		bins: ["bun"]
	}
	docker_compose: {
		ref: "github:docker/compose"
		global: true
		bins: ["docker-compose"]
	}
	fd: {
		ref: "github:sharkdp/fd"
		global: true
		bins: ["fd"]
	}
	difftastic: {
		ref: "github:Wilfred/difftastic"
		global: true
		bins: ["difft"]
	}
	opencode: {
		ref: "github:anomalyco/opencode"
		global: true
		bins: ["opencode"]
	}
	aichat: {
		ref: "github:sigoden/aichat"
		global: true
		bins: ["aichat"]
	}
	rclone: {
		ref: "github:rclone/rclone"
		global: true
		bins: ["rclone"]
	}
	ripgrep: {
		ref: "github:burntsushi/ripgrep"
		global: true
		bins: ["rg"]
	}
	fzf: {
		ref: "github:junegunn/fzf"
		global: true
		bins: ["fzf", "fzf-tmux"]
	}
	ruff: {
		ref: "github:astral-sh/ruff"
		bins: ["ruff"]
	}
	shfmt: {
		ref: "github:patrickvane/shfmt"
		bins: ["shfmt"]
	}
	shellcheck: {
		ref: "github:koalaman/shellcheck"
		bins: ["shellcheck"]
	}
	sops: {
		ref: "github:getsops/sops"
		bins: ["sops"]
	}
	uv: {
		ref: "github:astral-sh/uv"
		global: true
		bins: ["uv", "uvx"]
	}
	ffmpeg: {
		ref: "github:ffbinaries/ffbinaries-prebuilt"
		bins: ["ffmpeg", "ffprobe"]
		global: true
	}
	helix: {
		ref: "github:helix-editor/helix"
		global: true
		bins: ["hx"]
	}
	refactree: {
		ref: "github:lewtec/refactree-rs"
		global: true
		bins: ["rft"]
	}
	contapila: {
		ref: "github:lewtec/contapila"
		global: true
		bins: ["contapila"]
	}
	jless: {
		ref: "github:PaulJuliusMartinez/jless"
		global: true
		bins: ["jless"]
	}
	jq: {
		ref: "mise:jq"
		global: true
		bins: ["jq"]
	}
	gh: {
		ref: "github:cli/cli"
		global: true
		bins: ["gh"]
	}
	scc: {
		ref: "github:boyter/scc"
		global: true
		bins: ["scc"]
	}
	tirith: {
		ref: "tirith"
		global: true
		bins: ["tirith"]
	}
	lazygit: {
		ref: "github:jesseduffield/lazygit"
		global: true
		bins: ["lazygit"]
	}
	git_coworktree: {
		ref: "github:dwisiswant0/git-coworktree"
		global: true
		bins: ["git-coworktree"]
	}
	herdr: {
		ref: "github:ogulcancelik/herdr"
		global: true
		bins: ["herdr"]
	}
	herdr_reflow: {
		ref: "github:lewtec/herdr-reflow"
		global: true
		bins: ["herdr-reflow"]
	}
	beans: {
		ref: "github:hmans/beans"
		global: true
		bins: ["beans"]
	}
	nh: {
		ref: "github:nix-community/nh"
		global: true
		bins: ["nh"]
	}
	asciinema: {
		ref: "github:gvcgo/asciinema"
		global: true
		bins: ["acast"]
	}
	anydoc: {
		ref: "github:firecrawl/anydoc"
		global: true
		bins: ["anydoc"]
	}
	pixi: {
		ref: "github:prefix-dev/pixi"
		global: true
		bins: ["pixi"]
	}
	goftpd: {
		ref: "github:lewtec/goftpd"
		global: true
		bins: ["goftpd"]
	}
	direnv: {
		ref: "github:direnv/direnv"
		global: true
		bins: ["direnv"]
	}
	android_platform_tools: {
		ref: "android-platform-tools"
		global: true
		bins: ["adb", "fastboot"]
	}
	zlib: {
		ref: "github:heartleo/zlib"
		global: true
		bins: ["zlib"]
	}
	zword: {
		ref: "github:sai2fast/zword"
		global: true
		bins: ["zword", "zword-mcp"]
	}
}

modules: {
	fontconfig: {
		input: "self:modules/fontconfig"
		enable:      true
	}
	game_spawn: {
		input:  "self:modules/game_spawn"
		enable: runtime.goos == "linux"
	}
	
	script_directory: {input: "self:modules/script-directory", enable: true}
	mise: {input: "self:modules/mise", enable: true}
	nix: {input: "self:modules/nix", enable: true}
	herdr: {input: "self:modules/herdr", enable: true}
	helix: {input: "self:modules/helix", enable: true}
	grok: {input: "self:modules/grok", enable: true}
	codex: {input: "self:modules/codex", enable: true}
	opencode: {input: "self:modules/opencode", enable: true}
	aichat: {input: "self:modules/aichat", enable: true}
	user_services: {input: "self:modules/user-services", enable: true}
}

options: fontconfig: {
	serif:      "Fira Code"
	sans_serif: "Fira Code"
	monospace:  "Fira Code"
	emoji:      "Noto Color Emoji"
}

options: user_services: {
	enable: true
	services: {
		herdr: {
			name:        "herdr"
			command:     ["\(runtime.home)/.local/bin/herdr", "server"]
			description: "Herdr - terminal workspace manager for AI coding agents"
		}
		opencode: {
			name:        "opencode"
			command:     ["\(runtime.home)/.local/bin/opencode", "serve", "--service"]
			description: "OpenCode Server - AI Coding Agent Harness Server"
		}
	}
}

// ========== Base 16
inputs: {
	papirus: {
		from: "github:PapirusDevelopmentTeam/papirus-icon-theme"
		version: "HEAD"
	}
}
modules: {
	icons: {
		input: "core:base16-icons-linux"
		enable: runtime.hostname == "whiterun" || runtime.hostname == "riverwood"
	}

	base16: {
		input: "self:modules/base16"
		enable: true
	}

	base16_shell:     {input: "self:modules/base16-shell", enable: true}
	base16_helix:     {input: "self:modules/base16-helix", enable: true}
	base16_alacritty: {input: "self:modules/base16-alacritty", enable: true}
	base16_vscode:  {input: "self:modules/base16-vscode", enable: true}
	base16_sway:    {input: "self:modules/base16-sway", enable: true}
	base16_gtk:     {input: "self:modules/base16-gtk", enable: true}
	base16_rofi:    {input: "self:modules/base16-rofi", enable: true}
	base16_dunst:   {input: "self:modules/base16-dunst", enable: true}
	base16_tmux:    {input: "self:modules/base16-tmux", enable: true}
	base16_opencode: {input: "self:modules/base16-opencode", enable: true}
	base16_swaylock: {input: "self:modules/base16-swaylock", enable: true}
	base16_herdr:    {input: "self:modules/base16-herdr", enable: true}
	base16_grok:     {input: "self:modules/base16-grok", enable: true}
}

options: {
	icons: input_dir: "papirus:Papirus"
	base16: {
		// Gruvbox Material Light, Soft
		// https://github.com/tinted-theming/schemes/blob/spec-0.11/base16/gruvbox-material-light-soft.yaml
		mode: "light"
		palette: {
			base00: "#f2e5bc"
			base01: "#ebdbb2"
			base02: "#c9b99a"
			base03: "#a89984"
			base04: "#665c54"
			base05: "#654735"
			base06: "#3c3836"
			base07: "#282828"
			base08: "#c14a4a"
			base09: "#c35e0a"
			base0A: "#b47109"
			base0B: "#6c782e"
			base0C: "#4c7a5d"
			base0D: "#45707a"
			base0E: "#945e80"
			base0F: "#e78a4e"
		}
	}
}

// Webapps

lazy_tools: {
	helium_browser: {
		ref: "helium-browser"
		global: true
		bins: ["helium"]
	}
	rod_mcp: {
		ref: "github:lewtec/rod-mcp"
		global: true
		bins: ["rod-mcp"]
	}
}

modules: webapp: {
	input: "self:modules/webapp"
	enable: true
}
options: webapp: {
	default: {
		browser: "zen"
		webapp:  "helium"
	}
	apps: {
		main: {
			desktop_name: "Navegador"
			url: ""
		}
		workx: {
			profile: "XAI"
			desktop_name: "Trabson"
			url: ""
			extra_flags: [
				"--proxy-server",
				"socks5h://job-xai.stargazer-shark.ts.net:1080"
			]
		}
		"castable-iframe": {
			url:     "https://castable-iframe.vercel.app/"
			profile: "castable-iframe"
		}
		gemini: {
			url: "https://gemini.google.com"
		}
		element: {
			url:          "https://app.element.io"
			profile:      "element"
			desktop_name: "Element Matrix"
		}
		reemo: {
			url:          "https://reemo.io"
			desktop_name: "Remote control"
		}
		clickup: {
			url:          "https://clickup.com"
			desktop_name: "ClickUp"
		}
		facebook: {
			url:          "https://facebook.com"
			profile:      "facebook"
			desktop_name: "Facebook"
		}
		pocketcasts: {
			url:          "https://pocketcasts.com"
			desktop_name: "PocketCasts"
			icon:         "sound"
		}
		twitter: {
			url:          "https://twitter.com"
			profile:      "twitter"
			desktop_name: "Twitter"
		}
		"discord-pessoal": {
			url:          "https://discord.com/channels/me"
			profile:      "discord-pessoal"
			desktop_name: "Discord (pessoal)"
		}
		"discord-profissional": {
			url:          "https://discord.com/channels/me"
			profile:      "discord-profissional"
			desktop_name: "Discord (profissional)"
		}
		"youtube-tv": {
			url:          "https://youtube.com/tv"
			profile:      "youtube-tv"
			desktop_name: "YouTube (UI para TV)"
		}
		whatsapp: {
			url:          "web.whatsapp.com"
			profile:      "zap"
			desktop_name: "WhatsApp"
		}
		notion: {
			url:          "notion.so"
			profile:      "notion"
			desktop_name: "Notion"
		}
		duolingo: {
			url:          "duolingo.com"
			desktop_name: "Duolingo"
		}
		"youtube-music": {
			url:          "music.youtube.com"
			profile:      "youtubemusic"
			desktop_name: "Youtube Music"
		}
		planttext: {
			url:          "https://www.planttext.com/"
			desktop_name: "PlantText"
		}
		rainmode: {
			url:          "https://youtu.be/mPZkdNFkNps"
			desktop_name: "Tocar som de chuva"
			icon:         "weather-showers"
		}
		gmail: {
			url:          "gmail.com"
			desktop_name: "GMail"
		}
		keymash: {
			url:          "https://keyma.sh/learn"
			desktop_name: "keyma.sh: Keyboard typing train"
		}
		calendar: {
			url:          "https://calendar.google.com/calendar/u/0/r/customday"
			desktop_name: "Calendário"
			icon:         "x-office-calendar"
		}
		"twitch-dashboard": {
			url: "https://dashboard.twitch.tv/stream-manager"
		}
		"geforce-now": {
			url: "play.geforcenow.com"
		}
	}
}

// =========== Backup
// #rsyncnet_user: "de3163@de3163.rsync.net"
#rsyncnet_user: "de3163@rsyncnet"

#is_whiterun: runtime.hostname == "whiterun"
#is_riverwood: runtime.hostname == "riverwood"
#is_massan: runtime.goos == "darwin" && strings.Contains(runtime.hostname, "Air-de-Lucas")
#is_ravenrock: runtime.hostname == "ravenrock"
#is_grokbot: strings.HasPrefix(runtime.hostname, "grok-bot-vm-")
#is_openbot: runtime.hostname == "openbot"
#is_computer: #is_whiterun || #is_riverwood || #is_massan
// github:lewtec/skills is private. Leave this off so a new machine can
// home apply before anyone logs in or copies a token.
#should_have_skills: #is_whiterun || #is_riverwood || #is_massan || #is_ravenrock
#is_phone: runtime.is_phone
#remote_path: "backup/lucasew"

#backup_personal_repos: [string]: bool
#backup_personal_repos: {
	"personal-zettel-obsidian": #is_computer || #is_phone || #is_grokbot || #is_openbot
	"personal-beancount":       #is_computer || #is_phone || #is_grokbot || #is_openbot
	"personal-keepass":         #is_computer || #is_phone
	"personal-bookmarks":       #is_computer || #is_phone
	"personal-decsync":         #is_computer || #is_phone
	"personal-zettel-org":      #is_computer || #is_phone
	"personal-memes":           #is_computer || #is_phone || #is_grokbot || #is_openbot
	"personal-bots":            #is_massan || #is_phone || #is_grokbot || #is_openbot
	"personal-savegames":           #is_whiterun
	"personal-internal-playground": #is_whiterun || #is_massan || #is_grokbot || #is_openbot
}

backup: {
	actions: [
		for repo_name, enabled in #backup_personal_repos if enabled {
			name: "git repo \(repo_name)"
			kind: "git_repo_sync"
			src:  "\(runtime.home)/.personal/\(repo_name)"
			dst:  "\(#rsyncnet_user):git-personal/\(repo_name)"
		},
		if (#is_whiterun || #is_riverwood) {
			name: "cantgit"
			kind: "rsync"
			skip_permissions: true
			src:  "\(runtime.home)/WORKSPACE/CANTGIT/"
			dst:  "\(#rsyncnet_user):\(#remote_path)/CANTGIT"
		},
		if #is_phone {
			name:     "camera"
			kind:     "rsync"
			skip_permissions: true
			src:      "/sdcard/DCIM/Camera/"
			dst:      "\(#rsyncnet_user):\(#remote_path)/camera"
			excludes: [".thumbnails"]
		},
		if #is_phone {
			name:     "pictures"
			kind:     "rsync"
			skip_permissions: true
			src:      "/sdcard/Pictures/"
			dst:      "\(#rsyncnet_user):\(#remote_path)/pictures"
			excludes: [".thumbnails"]
		},
		if #is_phone {
			name:     "whatsapp media"
			kind:     "rsync"
			skip_permissions: true
			src:      "/sdcard/Android/media/com.whatsapp/WhatsApp/Media/"
			dst:      "\(#rsyncnet_user):\(#remote_path)/WhatsApp"
			excludes: [".Links", ".Statuses"]
		},
		if #is_phone {
			name: "whatsapp backups"
			kind: "rsync"
			skip_permissions: true
			src:  "/sdcard/Android/media/com.whatsapp/WhatsApp/Backups/"
			dst:  "\(#rsyncnet_user):\(#remote_path)/WhatsApp"
		},
		// if runtime.is_phone {
		// 	name: "termux packages list"
		// 	kind: "termux_packages_snapshot"
		// 	output: "\(runtime.home)/.cache/backup/termux/packages.txt"
		// },
		// Producer above is off; ~/.cache/backup/termux does not exist.
		// if #is_phone {
		// 	name: "termux sync home"
		// 	kind: "rsync"
		// 	skip_permissions: true
		// 	src:  "\(runtime.home)/.cache/backup/termux/"
		// 	dst:  "\(#rsyncnet_user):\(#remote_path)/termux/"
		// },
		// if #is_phone {
		// 	name:      "termux archive"
		// 	kind:      "archive"
		// 	input_dir: "\(runtime.home)/.cache/backup/termux"
		// 	output:    "\(runtime.home)/.cache/backup/termux.tar"
		// 	format:    "tar"
		// },
		// if #is_phone {
		// 	name: "termux archive upload"
		// 	kind: "rsync"
		// 	skip_permissions: true
		// 	src:  "\(runtime.home)/.cache/backup/termux.tar"
		// 	dst:  "\(#rsyncnet_user):\(#remote_path)/termux.tar"
		// },
	]
}

// ========== Agent skills

#skills: {
	if #should_have_skills {
		lewtec: {
			from: "github:lewtec/skills"
			version: "c6414cf76c9bf058b4263b5873e68ba5e473c9ac"
		}
	}
	modot: {
		from: "github:lewtec/modot"
	}
	// Local skills come straight from the workspace tree.
	// We reference the built-in "self" input directly below instead of
	// creating a pointless named alias like "skills_local_skills".
	local_skills: {
		from: "self:skills"
	}
}

#skills: [string]: {
	from: string
	version: string | *"HEAD"
	origin: string | *"skills"
	destination: string | *""
}

// ========== Agent definitions
// Same shape as #skills. Origin defaults to "agents/". Destination is
// ~/.grok/agents (Grok user agents) so spawn_subagent can see the type.

#agents: {
	if #should_have_skills {
		lewtec: {
			from:    #skills.lewtec.from
			version: #skills.lewtec.version
			origin:  "agents"
		}
	}
}

#agents: [string]: {
	from:        string
	version:     string | *"HEAD"
	origin:      string | *"agents"
	destination: string | *""
}

// One description per tree. The place field name is the target.
// Remote inputs are locked. self: is used directly. source maps merge.
#trees: {
	skills: {
		root:  ".agents/skills"
		input: "skills"
		items: #skills
		steps: "10_require": {
			op: "require"
			patterns: skill: "SKILL.md"
		}
	}
	agents: {
		root:  ".grok/agents"
		input: "agents"
		items: #agents
		steps: {}
	}
}

inputs: {
	for _, tree in #trees for name, src in tree.items if !strings.HasPrefix(src.from, "self") {
		"\(tree.input)_\(name)": {
			from:    src.from
			version: src.version
		}
	}
}

file: home: {
	for _, tree in #trees for name, value in tree.items {
		let path = [
			if value.destination == "" {tree.root},
			if value.destination != "" {"\(tree.root)/\(value.destination)"},
		][0]
		let ref = [
			if strings.HasPrefix(value.from, "self") {"self:\(value.origin)"},
			if !strings.HasPrefix(value.from, "self") {"\(tree.input)_\(name):\(value.origin)"},
		][0]
		"\(path)": {
			type: "place"
			source: "\(name)": ref
			steps:   tree.steps
		}
	}
}

file: home: {
	".config/herdr/config.toml": {
		values: {
			if runtime.goos == "darwin" {
				terminal: default_shell: "/opt/homebrew/bin/bash"
			}
		}
	}
	// zword-mcp needs an existing import root. The placeholder creates the
	// directory; drop binaries there to analyze them through the MCP server.
	"WORKSPACE/ZWORD/samples/.keep": {
		type: "text"
		values: content: ""
	}
}

// screentemp module
modules: {
	screentemp: {
		input: "self:modules/screentemp"
		enable: true
	}
	screentemp_gammastep: {
		input: "self:modules/screentemp-gammastep"
		enable: true
	}
}
options: screentemp: {
	location: {
		latitude:  -24
		longitude: -54
	}
	temperature: {
		day:   5500
		night: 3700
	}
}
