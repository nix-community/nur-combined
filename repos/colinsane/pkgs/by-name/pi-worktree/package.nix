{
  buildPackages,
  fetchFromGitHub,
  lib,
  mkPiExtension,
  nix-update-script,
}:
mkPiExtension (finalAttrs: {
  pname = "pi-worktree";
  version = "0.51.22";

  src = fetchFromGitHub {
    owner = "narumiruna";
    repo = "pi-extensions";
    tag = "@narumitw/pi-worktree@${finalAttrs.version}";
    hash = "sha256-9kFvT2s8r7JYgm28ykncLo8PLC9R7Ps5NWVGbAOGLC0=";
  };

  npmDepsFetcherVersion = 2;
  npmDepsHash = "sha256-U10X2DuM0bZg4EWt8lTnCXUsN0gmcg9IHka/OV4dyvc=";

  # XXX(2026-12-29): setting `npmWorkspace` at the toplevel like this causes dependencies (pi-tui-kit) to not be built.
  # npmWorkspace = "packages/pi-worktree";

  postPatch = ''
    # build/install only the toplevel package we're interested in, not `*`
    # substituteInPlace package.json \
    #   --replace-fail '"packages/*"' '"packages/pi-tui-kit", "packages/pi-worktree"'
    for i in $(ls packages); do
      case $i in
        (pi-tui-kit|pi-worktree) ;;
        (*) rm -rf "packages/$i" ;;
      esac
    done

    # fix entrypoint so Pi names this `"pi-worktree"` -- not `"dist"`
    mkdir -p packages/pi-worktree/extensions/pi-worktree
    echo 'export { default } from "../../dist/index.ts";' > packages/pi-worktree/extensions/pi-worktree/index.ts
    substituteInPlace packages/pi-worktree/package.json --replace-fail '"./dist/index.ts"' '"./extensions/pi-worktree"'
    ${lib.getExe buildPackages.jq} '.files = .files + ["extensions/pi-worktree"]' packages/pi-worktree/package.json \
      | ${lib.getExe buildPackages.sponge} packages/pi-worktree/package.json
  '';

  preInstall = ''
    export npmWorkspace="packages/pi-worktree"
  '';

  # fix dangling symlinks from node_modules/@narumitw/pi-xyz -> packages/pi-xyz.
  postInstall = ''
    rm $out/node_modules/@narumitw/{pi-tui-kit,pi-worktree}
    cp -R packages/{pi-tui-kit,pi-worktree} $out/node_modules/@narumitw
  '';

  # the other `@narumitw` packages (i.e. pi-tui-kit) must be built, else their package.json refers to non-existent `dist/` entries in the same package.
  # small tweaks to the nix packaging logic easily breaks that, so guard against it.
  installCheckPhase = ''
    runHook preInstallCheck
    test -d "$out/node_modules/@narumitw"
    for pack in $out/node_modules/@narumitw/*; do
      test -d "$pack/dist"
    done
    runHook postInstallCheck
  '';

  doInstallCheck = true;

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version"
      "branch"
    ];
  };

  meta = {
    description = "Pi extension for safe interactive Git worktree management and workspace switching";
    homepage = "https://github.com/narumiruna/pi-extensions/tree/main/packages/pi-worktree";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ colinsane ];
    platforms = lib.platforms.linux;
  };
})
