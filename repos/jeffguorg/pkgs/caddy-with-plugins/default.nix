{
  lib,
  stdenv,
  sources,
}:
let
  # build-caddy（xcaddy + modules.txt）发布的预编译包，nvfetcher 跟踪其 releases/latest
  # （nvfetcher.toml 的 caddy-bin-amd64-linux）。tag 形如 v<Caddy 版本>-<build-caddy 短 commit>。
  caddyBin = sources."caddy-bin-amd64-linux";
  version = lib.removePrefix "v" caddyBin.version;
  caddyVersion = builtins.head (lib.splitString "-" version);

  # 与 build-caddy 仓库的 modules.txt 保持一致，用于构建期自检。
  plugins = [
    "github.com/caddy-dns/tencentcloud"
    "github.com/mholt/caddy-webdav"
    "github.com/caddyserver/cache-handler"
    "github.com/tailscale/caddy-tailscale"
  ];
in
stdenv.mkDerivation {
  pname = "caddy";
  inherit version;

  src = caddyBin.src;

  # tarball 顶层就是静态链接的 caddy 可执行文件（没有目录），无需 patchelf。
  sourceRoot = ".";
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 caddy $out/bin/caddy

    runHook postInstall
  '';

  # 自检（同 nixpkgs 的 caddy.withPlugins）：二进制能在构建沙箱里运行、
  # 报告的 Caddy 版本与 tag 一致、plugins 都已编进二进制。
  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    echo "caddy version: $($out/bin/caddy version)"
    [[ "$($out/bin/caddy version)" == "v${caddyVersion} "* ]]

    $out/bin/caddy build-info | awk '$1 == "dep" { print $2 }' > built-modules.txt
    for module in ${toString plugins}; do
      if ! grep -qxF "$module" built-modules.txt; then
        echo "module not found in build info: $module"
        exit 1
      fi
    done

    runHook postInstallCheck
  '';

  meta = {
    description = "Caddy web server with extra modules (tencentcloud DNS, webdav, cache-handler, caddy-tailscale), prebuilt by build-caddy";
    homepage = "https://git.jeffthecoder.xyz/public/build-caddy";
    license = lib.licenses.asl20;
    # 上游只发布 linux/amd64 的 asset。
    platforms = [ "x86_64-linux" ];
    mainProgram = "caddy";
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
}
