# 嘉立创EDA 专业版（LCEDA Pro）闭源 Electron 发行包：官方只发带版本号的 zip，
# nixpkgs 无此包，NUR 里几份停在 3.2.x 且改用系统 electron 跑 resources/app。
# 这里按发行包原样解包、修 ELF 依赖并做桌面集成。
{
  lib,
  stdenv,
  autoPatchelfHook,
  makeWrapper,
  sources,
  alsa-lib,
  at-spi2-core,
  cairo,
  cups,
  dbus,
  expat,
  gdk-pixbuf,
  glib,
  gtk3,
  libdrm,
  libgbm,
  libGL,
  libglvnd,
  libarchive,
  libnotify,
  libpulseaudio,
  libx11,
  libxcb,
  libxcomposite,
  libxdamage,
  libxext,
  libxfixes,
  libxkbcommon,
  libxrandr,
  libxshmfence,
  nspr,
  nss,
  pango,
  pipewire,
  systemd,
  xdg-utils,
  zlib,
}:
let
  source = sources."lceda-pro-linux-x64";
in
stdenv.mkDerivation (finalAttrs: {
  pname = "zhyiheihei";
  inherit (source) version src;

  nativeBuildInputs = [
    libarchive
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = [
    alsa-lib
    at-spi2-core
    cairo
    cups
    dbus
    expat
    gdk-pixbuf
    glib
    gtk3
    libdrm
    libgbm
    libGL
    # libEGL.so.1 / libGLESv2.so.2 由 Electron 运行时 dlopen，必须在 lib 目录里
    libglvnd
    libnotify
    libpulseaudio
    libx11
    libxcb
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxkbcommon
    libxrandr
    libxshmfence
    nspr
    nss
    pango
    pipewire
    stdenv.cc.cc.lib
    zlib
  ];

  runtimeDependencies = [
    (lib.getLib systemd)
    xdg-utils
  ];

  # 96MB 的 Electron 主程序与 swiftshader 是发行方产物，不做 strip 改写。
  dontStrip = true;

  # 包内 EULA 的中文名没有打 UTF-8 标志位，Info-ZIP 的 unzip 会报
  # "mismatching local filename" 并让 stdenv 的 unzip hook 判失败；bsdtar 需要
  # UTF-8 locale 才不会把文件名当不可转换而跳过。
  unpackPhase = ''
    runHook preUnpack
    LC_ALL=C.UTF-8 bsdtar -xf $src
    runHook postUnpack
  '';

  sourceRoot = ".";

  installPhase = ''
    runHook preInstall

    mkdir -p $out/opt $out/bin
    cp -r lceda-pro $out/opt/lceda-pro
    chmod +x \
      $out/opt/lceda-pro/lceda-pro \
      $out/opt/lceda-pro/chrome-sandbox \
      $out/opt/lceda-pro/chrome_crashpad_handler

    # 官方 install.sh 只拷 lceda-pro/，但 Electron 在可执行文件同目录找 locales，
    # 缺了会退回 en-US 界面。4.1.117 的 zip 把 locales/ 放在 lceda-pro/ 旁边，
    # 4.1.128 起改成放进 lceda-pro/ 里，两种布局都要覆盖。
    if [ ! -d $out/opt/lceda-pro/locales ] && [ -d locales ]; then
      cp -r locales $out/opt/lceda-pro/locales
    fi

    install -Dm644 lceda-pro.xml $out/share/mime/packages/lceda-pro.xml

    # 桌面文件名 jlceda-pro 与窗口上报的 Wayland app_id 一致（GNOME 按该名归类窗口）。
    sed \
      -e 's|^Exec=.*|Exec=lceda-pro %f|' \
      -e 's|^Icon=.*|Icon=lceda-pro|' \
      $out/opt/lceda-pro/lceda-pro.dkt \
      | install -Dm644 /dev/stdin $out/share/applications/jlceda-pro.desktop

    for f in $out/opt/lceda-pro/icon/*.png; do
      size=$(basename "$f")
      size=''${size#icon_}
      size=''${size%.png}
      install -Dm644 "$f" "$out/share/icons/hicolor/$size/apps/lceda-pro.png"
      for mime in eprj eprj2 eprj3 epro epro2; do
        install -Dm644 "$f" "$out/share/icons/hicolor/$size/mimetypes/application-$mime.png"
      done
    done

    # chrome-sandbox 需要 setuid，store 里给不了，沿用官方 .dkt 的 --no-sandbox。
    # libEGL.so.1 / libGLESv2.so.2 是运行时 dlopen 的，没有 DT_NEEDED，autoPatchelf
    # 不会写进 RUNPATH（写在 postFixup 里也会被 autoPatchelf 整体覆盖），只能走
    # LD_LIBRARY_PATH；缺了 GPU 进程反复退出，只剩软件渲染。
    makeWrapper $out/opt/lceda-pro/lceda-pro $out/bin/lceda-pro \
      --add-flags "--no-sandbox --gtk-version=3" \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ libglvnd ]} \
      --suffix PATH : ${lib.makeBinPath [ xdg-utils ]}

    runHook postInstall
  '';

  meta = {
    changelog = "https://pro.lceda.cn/page/update-record";
    description = "嘉立创EDA 专业版（LCEDA Pro）PCB 设计客户端";
    homepage = "https://pro.lceda.cn/";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
    maintainers = [
      {
        github = "zhyiheihei";
        name = "zhyiheihei";
      }
    ];
    mainProgram = "lceda-pro";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
