{
  lib,
  stdenv,
  buildGoLatestModule,
  copyDesktopItems,
  desktop-file-utils,
  imagemagick,
  jq,
  libplist,
  makeDesktopItem,
  wrapGAppsHook3,
  cairo,
  gdk-pixbuf,
  glib,
  go_latest,
  gtk3,
  pango,
  poppler,

  sources,
  source ? sources.arcmd,
}:

buildGoLatestModule (finalAttrs: {
  inherit (source)
    pname
    version
    src
    vendorHash
    ;

  __structuredAttrs = true;

  subPackages = [ "cmd/arcmd" ];

  postPatch = ''
    sed -i -E "s/^go [0-9.]+$/go ${go_latest.version}/" go.mod
  '';

  # Upstream builds with cgo disabled; purego loads GTK + poppler at runtime.
  env.CGO_ENABLED = 0;

  tags = [
    "mygo_nodownload"
    "mygo_noinspector"
  ];

  ldflags = [
    "-s"
    "-X github.com/egoist/mygo.production=1"
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    # MyGo + ArcMD dlopen these by soname.
    "-r ${
      lib.makeLibraryPath [
        cairo
        gdk-pixbuf
        glib
        gtk3
        pango
        poppler
      ]
    }"
  ];

  # Adding RUNPATH with patchelf makes this non-PIE binary segfault at
  # startup, so Go linker sets it above.
  dontPatchELF = true;

  nativeBuildInputs = [
    jq
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    copyDesktopItems
    desktop-file-utils
    imagemagick
    wrapGAppsHook3
  ]
  ++ lib.optionals stdenv.hostPlatform.isDarwin [ libplist ];

  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [ gtk3 ];

  # ask tests serve fake model API on localhost.
  __darwinAllowLocalNetworking = true;

  preBuild = ''
    ldflags+=(
      -X "github.com/egoist/mygo.packageName=$(jq -r .name mygo.json)"
      -X "github.com/egoist/mygo.packageVersion=$(jq -r .version mygo.json)"
      -X "github.com/egoist/mygo.packageIdentifier=$(jq -r .identifier mygo.json)"
      -X "github.com/egoist/mygo.packageFileExtensions=$(
        jq -r '[.fileAssociations[].ext[] | ascii_downcase] | join(",")' mygo.json
      )"
    )
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "arcmd";
      desktopName = "ArcMD";
      exec = "arcmd %U";
      icon = "arcmd";
      startupWMClass = "arcmd";
    })
  ];

  postInstall =
    lib.optionalString stdenv.hostPlatform.isLinux ''
      for size in 256 512; do
        mkdir -p $out/share/icons/hicolor/''${size}x''${size}/apps
        magick "$(jq -r .icon mygo.json)" -resize ''${size}x''${size} \
          $out/share/icons/hicolor/''${size}x''${size}/apps/arcmd.png
      done

      # Define MIME types that shared-mime-info does not know, as mygo does.
      mkdir -p $out/share/mime/packages
      jq -r '
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>",
        "<mime-info xmlns=\"http://www.freedesktop.org/standards/shared-mime-info\">",
        (.fileAssociations[] | select(.mimeType | split("/")[1] | startswith("x-")) |
        "  <mime-type type=\"\(.mimeType | @html)\">",
        "    <comment>\(.name | @html)</comment>",
        (.ext[] | "    <glob pattern=\"*.\(. | @html)\"/>"),
        "  </mime-type>"),
        "</mime-info>"
      ' mygo.json > $out/share/mime/packages/arcmd.xml
    ''
    # app bundle `mygo build` makes: MyGo reads its Info.plist through
    # NSBundle, + Finder opens files only in bundled executable.
    + lib.optionalString stdenv.hostPlatform.isDarwin ''
      name=$(jq -r .name mygo.json)
      app=$out/Applications/$name.app
      mkdir -p $app/Contents/{MacOS,Resources}
      mv $out/bin/arcmd $app/Contents/MacOS/$name
      ln -s $app/Contents/MacOS/$name $out/bin/arcmd

      cp "$(jq -r .macos.icon mygo.json)" $app/Contents/Resources/AppIcon.icns
      jq -r '.resources[]' mygo.json | while read -r resource; do
        cp -r "$resource" $app/Contents/Resources/
      done

      minos=$(otool -l $app/Contents/MacOS/$name | awk '/LC_BUILD_VERSION/ { found = 1 } found && $1 == "minos" { print $2; exit }')
      jq --arg minos "$minos" '
        {
          CFBundleName: .name,
          CFBundleDisplayName: .name,
          CFBundleIdentifier: .identifier,
          CFBundleVersion: .version,
          CFBundleShortVersionString: .version,
          CFBundleExecutable: .name,
          CFBundlePackageType: "APPL",
          CFBundleInfoDictionaryVersion: "6.0",
          LSMinimumSystemVersion: (.macos.minimumSystemVersion // $minos),
          NSPrincipalClass: "NSApplication",
          NSHighResolutionCapable: true,
          NSSupportsAutomaticGraphicsSwitching: true,
          CFBundleIconFile: "AppIcon.icns",
          NSHumanReadableCopyright: .copyright,
          CFBundleDocumentTypes: [.fileAssociations[] | {
            CFBundleTypeName: .name,
            CFBundleTypeRole: (.role // "Editor"),
            LSHandlerRank: "Default",
            CFBundleTypeExtensions: .ext,
            CFBundleTypeMIMETypes: [.mimeType]
          }]
        }
        + (.macos.infoPlist // {})
      ' mygo.json > Info.json
      plistutil -i Info.json -o $app/Contents/Info.plist -f xml
      printf 'APPL????' > $app/Contents/PkgInfo
    '';

  # copyDesktopItems runs after postInstall.
  preFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    desktop-file-edit \
      --set-comment="$(jq -r .linux.comment mygo.json)" \
      $(jq -r '.linux.categories[] | "--add-category=" + .' mygo.json) \
      $(jq -r '.fileAssociations[].mimeType | "--add-mime-type=" + .' mygo.json) \
      $out/share/applications/arcmd.desktop
  '';

  meta = {
    description = "Native Markdown editor with Arc-inspired design";
    homepage = "https://arcmd.wl.do";
    changelog = "https://github.com/Ciao1019/ArcMD/blob/v${finalAttrs.version}/CHANGELOG.md";
    license = with lib.licenses; [
      mit
      # Embedded KaTeX fonts
      ofl
    ];
    maintainers = with lib.maintainers; [ moraxyc ];
    mainProgram = "arcmd";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
})
