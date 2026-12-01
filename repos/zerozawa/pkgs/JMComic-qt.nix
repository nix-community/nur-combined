{
  lib,
  python313Packages,
  fetchFromGitHub,
  fetchPypi,
  makeDesktopItem,
  copyDesktopItems,
  makeWrapper,
  qt6,
  vulkan-loader,
  sr-vulkan,
  addDriverRunpath,
  ...
}:
let
  jmcomic = python313Packages.buildPythonPackage rec {
    pname = "jmcomic";
    version = "2.7.12";
    pyproject = true;
    src = fetchPypi {
      inherit pname version;
      hash = "sha256-0absXwk17NSS5HwTiwq/qIFfYkVMQrbSREreXQDYW7E=";
    };
    build-system = with python313Packages; [ setuptools ];
    dependencies = with python313Packages; [
      curl-cffi
      pillow
      pycryptodome
      pyyaml
    ];
    doCheck = false;
    pythonImportsCheck = [ "jmcomic" ];
  };
in
python313Packages.buildPythonApplication rec {
  pname = "JMComic-qt";
  version = "1.3.8";

  src = fetchFromGitHub {
    owner = "tonquer";
    repo = "JMComic-qt";
    rev = "v${version}";
    hash = "sha256-L3rQLXhzQRZY/vFCixiMrAxS2v9JGVLoj4RZMOcnzgs=";
  };

  format = "other";

  nativeBuildInputs = [
    copyDesktopItems
    makeWrapper
    addDriverRunpath
  ];

  buildInputs = [
    qt6.qtbase
    qt6.qtwayland
    vulkan-loader
  ];

  propagatedBuildInputs = with python313Packages; [
    pyside6
    pillow
    pillow-jxl-plugin
    cachetools
    lxml
    pycryptodomex
    pysocks
    natsort
    curl-cffi
    webdavclient3
    tqdm
    pysmb
    smbprotocol
    beautifulsoup4
    setuptools
    jmcomic
    sr-vulkan # This now includes models
  ];

  # Since 1.3.8 upstream no longer commits src/images_rc.py; generate it from
  # res/images.qrc with Qt's rcc (same as picacg-qt).
  buildPhase = ''
    runHook preBuild

    ${qt6.qtbase}/libexec/rcc -g python res/images.qrc -o src/images_rc.py

    runHook postBuild
  '';

  dontConfigure = true;
  dontWrapQtApps = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/jmcomic-qt
    cp -r src/* $out/share/jmcomic-qt/
    cp -r lib $out/share/jmcomic-qt/

    # Link sr_vulkan from its site-packages
    for site_packages in ${sr-vulkan}/lib/python*/site-packages; do
      if [ -d "$site_packages/sr_vulkan" ]; then
        ln -s "$site_packages/sr_vulkan" $out/share/jmcomic-qt/
        # Also link model packages that are now in sr-vulkan's site-packages
        for model_path in $site_packages/sr_vulkan_model_*; do
          if [ -d "$model_path" ]; then
            ln -s "$model_path" $out/share/jmcomic-qt/
          fi
        done
        break
      fi
    done

    mkdir -p $out/bin

    cat > $out/bin/JMComic-qt << EOF
    #!${python313Packages.python.interpreter}
    import sys
    import os

    install_dir = "$out/share/jmcomic-qt"
    sys.path.insert(0, install_dir)
    os.chdir(install_dir)

    os.environ["LD_LIBRARY_PATH"] = os.path.join(install_dir, "lib", "linux") + ":" + os.environ.get("LD_LIBRARY_PATH", "")

    exec(compile(open(os.path.join(install_dir, "start.py")).read(), "start.py", "exec"))
    EOF

    chmod +x $out/bin/JMComic-qt

    wrapProgram $out/bin/JMComic-qt \
      --set QT_PLUGIN_PATH "${qt6.qtbase}/lib/qt-6/plugins" \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath buildInputs}" \
      --prefix LD_LIBRARY_PATH : "${vulkan-loader}/lib"

    mkdir -p $out/share/pixmaps
    cp $src/res/icon/logo_round.png $out/share/pixmaps/JMComic.png

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "JMComic-qt";
      desktopName = "JMComic";
      comment = "禁漫天堂，18comic，使用qt实现的PC客户端";
      exec = "JMComic-qt %u";
      icon = "JMComic";
      terminal = false;
      type = "Application";
      categories = [
        "Graphics"
        "Network"
      ];
    })
  ];

  doCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    PYTHONPATH="$out/share/jmcomic-qt:$PYTHONPATH" ${python313Packages.python.interpreter} - <<'PY'
    import images_rc
    from PySide6.QtGui import QImage

    assert not QImage(":/png/icon/logo_round.png").isNull(), "Generated qrc resources are unavailable"
    PY

    runHook postInstallCheck
  '';

  meta = with lib; {
    description = "禁漫天堂PC客户端（支持window、Linux和macOS），界面使用QT";
    homepage = "https://github.com/tonquer/JMComic-qt";
    license = licenses.lgpl3;
    platforms = platforms.linux;
    mainProgram = "JMComic-qt";
    sourceProvenance = with sourceTypes; [ fromSource ];
  };
}
