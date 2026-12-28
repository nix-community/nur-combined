# Weekly update allow-list. scripts/update.py and .github/workflows/update.yml
# read this file with `nix eval --file ./updates.nix --json`.
# A package is updated only when it appears here.
[
  # AI tools. Only accept the selected stable tag family and Linux artifact.
  {
    attribute = "paseo-bun";
    file = "pkgs/paseo-bun/default.nix";
    owner = "maci0";
    repo = "paseo-bun";
    kind = "github-asset";
    asset = "paseo-bun-desktop-{version}-linux-x64-aot.tar.gz";
    tagPrefix = "bun-aot-v";
    versionPattern = "[0-9]+[.][0-9]+[.][0-9]+-bun[.][0-9]+";
    # The latest release can be a source-only v* tag without AOT bundles.
    findAsset = true;
  }
  {
    attribute = "codexhub";
    file = "pkgs/codexhub/default.nix";
    owner = "happy-loki";
    repo = "codexhub";
    kind = "github-asset";
    asset = "CodexHub.Linux.x86_64.AppImage";
    tagPrefix = "v";
  }
  {
    attribute = "cc-switch";
    file = "pkgs/cc-switch/default.nix";
    owner = "farion1231";
    repo = "cc-switch";
    kind = "cc-switch";
    asset = "";
  }
  {
    attribute = "dsh-gtk";
    file = "pkgs/dsh-gtk/default.nix";
    owner = "abcabc0330";
    repo = "dsh-gtk";
    kind = "github-archive";
    asset = "";
    tagPrefix = "v";
  }
  {
    attribute = "paseo-tray";
    file = "pkgs/paseo-tray/default.nix";
    owner = "ArcticLampyrid";
    repo = "paseo-tray";
    kind = "github-rev";
    asset = "";
    cargoLock = true;
  }
  {
    attribute = "herdr-corral";
    file = "pkgs/herdr-corral/default.nix";
    owner = "xifan2333";
    repo = "herdr-corral";
    kind = "github-asset";
    asset = "herdr-corral-{version}-x86_64.tar.xz";
    tagPrefix = "v";
    sourceArchive = true;
  }
  {
    attribute = "thyra";
    file = "pkgs/thyra/default.nix";
    owner = "Yubo-Cao";
    repo = "thyra";
    kind = "github-asset";
    asset = "thyra-linux-x64.tar.xz";
    tagPrefix = "v";
    sourceArchive = true;
  }
  {
    attribute = "deepseek-harness-eac";
    file = "pkgs/deepseek-harness-eac/default.nix";
    owner = "Ebony-Vinyl";
    repo = "EAC-Desktop";
    kind = "github-asset";
    asset = "Deepseek.Harness.EAC_{version}_amd64.deb";
    tagPrefix = "v";
    findAsset = true;
  }
  {
    attribute = "autohand-cli";
    file = "pkgs/autohand-cli/default.nix";
    owner = "autohandai";
    repo = "code-cli";
    kind = "github-asset";
    asset = "autohand-linux-x64";
    tagPrefix = "v";
    sourceArchive = true;
  }
  {
    attribute = "stakpak";
    file = "pkgs/stakpak/default.nix";
    owner = "stakpak";
    repo = "agent";
    kind = "github-asset";
    asset = "stakpak-linux-x86_64.tar.gz";
    tagPrefix = "v";
    sourceArchive = true;
  }
  {
    attribute = "hc-tui";
    file = "pkgs/hc-tui/default.nix";
    owner = "followcat";
    repo = "hc-tui";
    kind = "github-asset";
    asset = "hc-tui-{version}-x86_64-unknown-linux-musl.tar.gz";
    tagPrefix = "v";
  }
  {
    attribute = "hapi";
    file = "pkgs/hapi/default.nix";
    owner = "tiann";
    repo = "hapi";
    kind = "github-asset";
    asset = "hapi-linux-x64-baseline.tar.gz";
    tagPrefix = "v";
    sourceArchive = true;
  }
  {
    attribute = "vtcode";
    file = "pkgs/vtcode/default.nix";
    owner = "vinhnx";
    repo = "VTCode";
    kind = "github-asset";
    asset = "vtcode-{version}-x86_64-unknown-linux-musl.tar.gz";
    tagPrefix = "";
    sourceArchive = true;
  }
  {
    attribute = "token-monitor";
    daily = true;
    file = "pkgs/token-monitor/sources.nix";
    owner = "Javis603";
    repo = "token-monitor";
    kind = "github-asset";
    asset = "Token-Monitor-{version}.AppImage";
    tagPrefix = "v";
  }

  {
    attribute = "qoder-cn";
    file = "pkgs/qoder-cn/default.nix";
    owner = "";
    repo = "";
    kind = "http-version";
    asset = "";
    versionUrl = "https://qoder-app.oss-cn-beijing.aliyuncs.com/qoder-app/releases/latest/Qoder-CN-linux-amd64.deb";
    versionHeader = "x-oss-meta-version";
    fileUrl = "https://qoder-app.oss-cn-beijing.aliyuncs.com/qoder-app/releases/{version}/Qoder-CN-linux-amd64.deb";
  }
  {
    attribute = "qoder";
    file = "pkgs/qoder/default.nix";
    owner = "";
    repo = "";
    kind = "http-version";
    asset = "";
    versionUrl = "https://download.qoder.com/qoder-app/releases/latest-linux.yml";
    versionHeader = "";
    versionPattern = "(?m)^version:\\s*(\\S+)";
    fileUrl = "https://download.qoder.com/qoder-app/releases/{version}/Qoder-linux-amd64.deb";
  }
  {
    attribute = "trae-cn";
    file = "pkgs/trae-cn/default.nix";
    owner = "";
    repo = "";
    kind = "http-version";
    asset = "";
    versionUrl = "https://api.trae.ai/icube/api/v1/native/version/trae/cn/latest";
    versionHeader = "";
    versionPattern = "https://lf-cdn\\.trae\\.com\\.cn/obj/trae-com-cn/pkg/app/releases/stable/([^/]+)/linux/TRAE_CN-linux-x64\\.deb";
    fileUrl = "https://lf-cdn.trae.com.cn/obj/trae-com-cn/pkg/app/releases/stable/{version}/linux/TRAE_CN-linux-x64.deb";
  }
  {
    attribute = "typora";
    file = "pkgs/typora/sources.nix";
    owner = "obgnail";
    repo = "typora_plugin";
    kind = "typora-plugin";
    asset = "typora-plugin@v{version}.zip";
  }
  {
    attribute = "animeko";
    file = "pkgs/animeko/default.nix";
    owner = "open-ani";
    repo = "animeko";
    kind = "github-asset";
    asset = "ani-{version}-linux-x86_64.appimage";
  }
  {
    attribute = "claude-cage";
    file = "pkgs/claude-cage/default.nix";
    owner = "Lee-xeo";
    repo = "Claude-Cage";
    kind = "github-asset";
    asset = "Cage-{version}-linux-amd64.deb";
  }
  {
    attribute = "botmux";
    file = "pkgs/botmux/default.nix";
    owner = "deepcoldy";
    repo = "botmux";
    kind = "github-asset";
    asset = "botmux-linux-x64";
  }
  {
    attribute = "xjtutoolbox";
    file = "pkgs/xjtutoolbox/default.nix";
    owner = "yan-xiaoo";
    repo = "XJTUToolBox";
    kind = "github-asset";
    asset = "XJTUToolbox-linux-x86_64.AppImage";
  }
  {
    attribute = "xjtu-course-genius";
    file = "pkgs/xjtu-course-genius/default.nix";
    owner = "Hz162";
    repo = "XJTU-Course-Genius";
    kind = "github-asset";
    asset = "XJTU-Course-Genius-linux-x64.deb";
  }
  {
    attribute = "hokit";
    file = "pkgs/hokit/default.nix";
    owner = "yabi-zzh";
    repo = "HoKit";
    kind = "github-asset";
    asset = "HoKit-linux-x86_64-{version}.AppImage";
  }
  {
    attribute = "xjtu-dzhz";
    file = "pkgs/xjtu-dzhz/default.nix";
    owner = "xjtu-dzhz";
    repo = "dzhz";
    kind = "github-asset";
    asset = "xjtu-dzhz_{version}_amd64.deb";
  }
  {
    attribute = "crm";
    file = "pkgs/crm/default.nix";
    owner = "wtklbm";
    repo = "crm";
    kind = "github-source";
    asset = "";
  }
  {
    attribute = "grub-theme-dedsec";
    file = "pkgs/grub-theme-dedsec/default.nix";
    owner = "VandalByte";
    repo = "dedsec-grub2-theme";
    kind = "github-rev";
    asset = "";
  }
  {
    attribute = "tela-icon-theme";
    file = "pkgs/tela-icon-theme/default.nix";
    owner = "vinceliuice";
    repo = "Tela-icon-theme";
    kind = "github-rev";
    asset = "";
  }
  {
    attribute = "whitesur-kde";
    file = "pkgs/whitesur-kde/default.nix";
    owner = "vinceliuice";
    repo = "WhiteSur-kde";
    kind = "github-rev";
    asset = "";
  }

  {
    attribute = "breath-wallpapers";
    file = "pkgs/breath-wallpapers/default.nix";
    owner = "manjaro-contrib";
    repo = "artwork-themes-breath";
    kind = "github-rev";
    asset = "";
  }
  {
    attribute = "endeavouros-wallpapers";
    file = "pkgs/endeavouros-wallpapers/default.nix";
    owner = "endeavouros-team";
    repo = "Branding";
    kind = "github-rev";
    asset = "";
  }
  {
    attribute = "endeavouros-community-wallpapers";
    file = "pkgs/endeavouros-community-wallpapers/default.nix";
    owner = "EndeavourOS-Community-Editions";
    repo = "Community-wallpapers";
    kind = "github-rev";
    asset = "";
  }
  {
    attribute = "ohos-sdk";
    file = "pkgs/ohos-sdk/default.nix";
    owner = "";
    repo = "";
    kind = "ohos-sdk";
    asset = "";
    versionUrl = "https://aur.archlinux.org/cgit/aur.git/plain/.SRCINFO?h=ohos-sdk";
  }
  {
    attribute = "hdx";
    file = "pkgs/hdx/default.nix";
    owner = "chawyehsu";
    repo = "hdx";
    kind = "github-asset";
    asset = "hdx-x86-64-pc-windows-msvc.zip";
  }
  {
    attribute = "deveco-studio";
    file = "pkgs/deveco-studio/versions.json";
    owner = "alex3236";
    repo = "devecostudio-linux";
    kind = "huawei-archive";
    daily = true;
  }
  {
    attribute = "deveco-command-line-tools";
    file = "pkgs/deveco-studio/versions.json";
    owner = "alex3236";
    repo = "devecostudio-linux";
    kind = "huawei-archive";
  }
  {
    attribute = "deveco-ascf-plugin";
    file = "pkgs/deveco-studio/versions.json";
    kind = "huawei-archive";
  }
  {
    attribute = "deveco-code-plugin";
    file = "pkgs/deveco-studio/versions.json";
    kind = "huawei-archive";
  }
  {
    attribute = "ohpm-repo";
    file = "pkgs/deveco-studio/versions.json";
    kind = "huawei-archive";
  }
  {
    attribute = "deveco-cli";
    file = "pkgs/deveco-cli/package-lock.json";
    versionUrl = "https://registry.npmjs.org/@deveco%2fdeveco-cli/stable";
    kind = "deveco-cli";
  }
  {
    attribute = "deveco-testing-hypium";
    file = "pkgs/deveco-testing-hypium/wheels.json";
    kind = "deveco-hypium";
  }
]
