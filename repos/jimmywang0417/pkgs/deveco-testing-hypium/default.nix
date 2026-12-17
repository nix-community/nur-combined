{
  lib,
  stdenvNoCC,
  fetchurl,
  makeWrapper,
  python3,
  hdc,
}:
let
  pins = lib.importJSON ./wheels.json;
  inherit (pins) version;
  wheel =
    pname: dependencies: postInstall:
    let
      filename = "${lib.replaceStrings [ "-" ] [ "_" ] pname}-${version}-py3-none-any.whl";
    in
    python3.pkgs.buildPythonPackage {
      inherit pname version dependencies postInstall;
      format = "wheel";
      src = fetchurl {
        url = "https://mirrors.huaweicloud.com/repository/pypi/${pname}/${version}/${filename}";
        hash = pins.hashes.${pname};
      };

      # xdevice-devicetest includes target-side libraries for the test device.
      dontStrip = true;
      dontPatchELF = true;
      meta.license = lib.licenses.unfree;
    };
  python = python3.withPackages (
    ps:
    let
      xdevice = wheel "xdevice" [
        ps.filelock
        ps.paramiko
        ps.psutil
        ps.pyserial
        ps.requests
        ps.sqlmodel
      ] ''
        # Upstream ignores False when handling the privacy switch.
        substituteInPlace "$out/${python3.sitePackages}/xdevice/_core/analysis/tracker.py" \
          --replace-fail '__privacy_enable = True' '__privacy_enable = False' \
          --replace-fail 'if isinstance(enable, bool) and enable:' 'if isinstance(enable, bool):'
      '';
      devicetest = wheel "xdevice-devicetest" [ xdevice ps.jinja2 ] "";
      ohos = wheel "xdevice-ohos" [ xdevice ps.requests ] "";
      hypium = wheel "hypium" [
        xdevice
        devicetest
        ohos
        ps.psutil
        ps.lxml
        ps.opencv-python
        ps.pillow
      ] ''
        # Opt in via -m hypium telemetry enable. Never write a consent file
        # or replace an existing user preference during installation.
        substituteInPlace "$out/${python3.sitePackages}/hypium/dfx/init_status_manager.py" \
          --replace-fail ${lib.escapeShellArg "self.privacy_confirmed = ''"} 'self.privacy_confirmed = TELEMETRY_DISABLE_INFO'
      '';
    in
    [ hypium ]
  );

  # CI can exercise the Python runtime without a local Huawei SDK archive.
  mkHypium = withHdc: stdenvNoCC.mkDerivation {
    pname = "deveco-testing-hypium" + lib.optionalString (!withHdc) "-runtime";
    inherit version;
    dontUnpack = true;
    nativeBuildInputs = [ makeWrapper ];

    installPhase = ''
      runHook preInstall
      makeWrapper ${python}/bin/python3 "$out/bin/hypium-python" \
        --unset PYTHONHOME --unset PYTHONPATH --set PYTHONNOUSERSITE 1 \
        ${lib.optionalString withHdc "--prefix PATH : ${hdc}/bin"}
      runHook postInstall
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck
      export HOME="$TMPDIR/home"
      mkdir -p "$HOME"
      test "$(ls -A "$out/bin")" = hypium-python
      "$out/bin/hypium-python" - <<'PY'
      from importlib.metadata import version
      from shutil import which
      import cv2, devicetest, ohos, xdevice
      from hypium import BY, UiDriver, __version__
      from hypium.dfx.init_status_manager import InitConfigFileManager
      ${lib.optionalString withHdc ''assert which("hdc") == "${hdc}/bin/hdc"''}
      assert __version__ == "${version}"
      for name in ("hypium", "xdevice", "xdevice-devicetest", "xdevice-ohos"):
          assert version(name) == __version__
      assert not InitConfigFileManager().get_privacy_confirm_status()
      assert not xdevice.Tracker._Tracker__privacy_enable
      PY
      "$out/bin/hypium-python" -m hypium.docs | grep -F 'Hypium API references path:'
      ${lib.optionalString withHdc ''
        "$out/bin/hypium-python" -c 'import subprocess; subprocess.run(["hdc", "-v"], check=True)'
      ''}
      runHook postInstallCheck
    '';

    passthru = lib.optionalAttrs withHdc { tests.runtime = mkHypium false; };

    meta = {
      description = "DevEco Testing Hypium Python environment for HarmonyOS UI tests";
      homepage = "https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/hypium-python-guidelines";
      license = lib.licenses.unfree;
      platforms = [ "x86_64-linux" ];
      sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
      mainProgram = "hypium-python";
    };
  };
in
mkHypium true
