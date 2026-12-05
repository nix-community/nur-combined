{
  lib,
  coreutils,
  pandoc,
  chromium,
  writeShellApplication,
  makeDesktopItem,
  symlinkJoin,
  writeTextDir,
  # 页面字体（值会被原样放进 CSS 的引号里）
  serifFont ? "Source Serif 4",
  cjkSerifFont ? "Noto Serif CJK SC",
  codeFont ? "Maple Mono NF CN",
  mathFont ? "Noto Sans Math",
  fontSize ? "16px",
  # 内容
  template ? ./template.html,
  style ? ./style.css,
  extraCss ? "",
  highlightStyle ? "tango",
  lang ? "zh-CN",
  # 追加参数
  extraPandocArgs ? [ ],
  extraChromiumArgs ? [ ],
}:
let
  name = "chromium-markdown-reader";
  desktopName = "Markdown Reader";

  css =
    builtins.replaceStrings
      [
        "@SERIF_FONT@"
        "@CJK_SERIF_FONT@"
        "@CODE_FONT@"
        "@MATH_FONT@"
        "@FONT_SIZE@"
        "@@EXTRA_CSS@@"
      ]
      [
        serifFont
        cjkSerifFont
        codeFont
        mathFont
        fontSize
        extraCss
      ]
      (builtins.readFile style);

  templateFile = builtins.toFile "${name}-template.html" (
    builtins.replaceStrings [ "@CSS@" ] [ css ] (builtins.readFile template)
  );

  app = writeShellApplication {
    inherit name;

    runtimeInputs = [
      coreutils
      pandoc
      chromium
    ];

    text = ''
      usage() {
        cat <<'EOF'
      Usage: chromium-markdown-reader <file.md> [chromium args...]

      把 Markdown 渲染成单文件 HTML（MathML + 代码高亮），
      然后用 chromium --app 打开。其余参数会透传给 chromium。

      环境变量：
        TMPDIR  生成的 HTML 存放位置（默认 /tmp）
      EOF
      }

      if [ "$#" -lt 1 ]; then
        usage >&2
        exit 2
      fi

      case "$1" in
        -h | --help)
          usage
          exit 0
          ;;
      esac

      md=$1
      shift

      if [ ! -f "$md" ]; then
        echo "chromium-markdown-reader: 找不到文件: $md" >&2
        exit 1
      fi

      md=$(realpath "$md")

      dir=$(mktemp -d "''${TMPDIR:-/tmp}/${name}.XXXXXXXX")
      # 固定用 ASCII 文件名：chromium 的 --app=file://… 不一定会对非 ASCII
      # 路径做百分号编码，中文文件名会退回成 chrome://newtab。
      html="$dir/document.html"

      pandoc "$md" \
        --from markdown \
        --standalone \
        --template ${lib.escapeShellArg (toString templateFile)} \
        --mathml \
        --highlight-style=${lib.escapeShellArg highlightStyle} \
        --variable "lang=${lang}" \
        --metadata "title=$(basename "$md")" \
        ${lib.escapeShellArgs extraPandocArgs} \
        --output "$html"

      # HTML 放在 mktemp 目录里，留给 chromium 打开；/tmp 由系统清理。
      #
      # 每次启动都用独立的一次性 profile：否则 chromium 会把 --app 转发给
      # 已在运行的 app 模式会话（incorrect profile type），新窗口不会出现。
      exec chromium \
        --app="file://$html" \
        --user-data-dir="$dir/profile" \
        --no-first-run \
        --no-default-browser-check \
        ${lib.escapeShellArgs extraChromiumArgs} \
        "$@"
    '';

    meta = {
      description = "把 Markdown 渲染成带 MathML 与代码高亮的 HTML，并用 chromium app 窗口打开";
      mainProgram = name;
      license = lib.licenses.mit;
      platforms = lib.platforms.linux;
    };
  };

  desktopItem = makeDesktopItem {
    inherit name desktopName;
    comment = "用 chromium 阅读 Markdown（MathML + 代码高亮）";
    exec = "${lib.getExe app} %f";
    icon = name;
    mimeTypes = [
      "text/markdown"
      "text/x-markdown"
    ];
    categories = [
      "Utility"
      "TextTools"
    ];
    keywords = [
      "markdown"
      "reader"
      "documentation"
    ];
    terminal = false;
  };

  # 把图标装进 hicolor 主题，desktop item 里的 Icon= 只写名字。
  icons = writeTextDir "share/icons/hicolor/scalable/apps/${name}.svg" (builtins.readFile ./icon.svg);
in
symlinkJoin {
  inherit name;

  paths = [
    app
    desktopItem
    icons
  ];

  passthru = {
    inherit app desktopItem;
  };

  inherit (app) meta;
}
