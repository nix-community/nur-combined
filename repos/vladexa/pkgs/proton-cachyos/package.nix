# if you want this updated it's better to file a PR than wait for me to update it
# i'm a lazy bum
{
  lib,
  stdenvNoCC,
  fetchzip,
  # writeScript,
  # Can be overridden to alter the display name in steam
  # This could be useful if multiple versions should be installed together
  steamDisplayName ? "Proton-CachyOS",
  # Can be overriden to x86_64_v3, and possibly arm64 but I can't test the last one.
  # I'm probably using v3
  archVersion ? "x86_64",
  withLLVM ? false,
  gitUpdater,
}:
assert lib.assertMsg (!(archVersion == "arm64" && withLLVM)) "There are no LLVM builds for arm64";
stdenvNoCC.mkDerivation (
  finalAttrs:
  let
    fullname = "proton-cachyos-${finalAttrs.version}-slr-${archVersion}${lib.optionalString withLLVM "-llvm"}";
    hashes = {
      gcc = {
        x86_64 = "sha256-V9x+cu+J+YquCt8lbNoPIQQ3IT8e9cTdveFdOq0BjNQ=";
        x86_64_v3 = "sha256-Ju4kGiUWVXOV152xVSaIC5XpzS8Eqav5DTOFB71/Y0E=";
        arm64 = "sha256-QpIDYpiW4C6814MfkJ7J8S+vJ13Lcm+r5FeFj50uHZE=";
      };
      llvm = {
        x86_64 = "sha256-V9x+cu+J+YquCt8lbNoPIQQ3IT8e9cTdveFdOq0BjNQ=";
        x86_64_v3 = "sha256-Ju4kGiUWVXOV152xVSaIC5XpzS8Eqav5DTOFB71/Y0E=";
      };
    };
  in
  {
    pname = "proton-cachyos-bin-${archVersion}${lib.optionalString withLLVM "-llvm"}";
    version = "11.0-20261204";

    src = fetchzip {
      url = "https://github.com/CachyOS/proton-cachyos/releases/download/cachyos-${finalAttrs.version}-slr/${fullname}.tar.xz";
      hash = hashes.${if withLLVM then "llvm" else "gcc"}.${archVersion};
    };

    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;

    outputs = [
      "out"
      "steamcompattool"
    ];

    installPhase = ''
      runHook preInstall

      # Make it impossible to add to an environment. You should use the appropriate NixOS option.
      # Also leave some breadcrumbs in the file.
      echo "${finalAttrs.pname} should not be installed into environments. Please use programs.steam.extraCompatPackages instead." > $out

      mkdir $steamcompattool
      ln -s $src/* $steamcompattool
      rm $steamcompattool/compatibilitytool.vdf
      cp $src/compatibilitytool.vdf $steamcompattool

      runHook postInstall
    '';

    preFixup = ''
      substituteInPlace "$steamcompattool/compatibilitytool.vdf" \
        --replace-fail "${fullname}" "${steamDisplayName}"
    '';

    passthru.updateScript = gitUpdater {
      rev-prefix = "cachyos-";
      rev-suffix = "-slr";
      url = "https://github.com/CachyOS/proton-cachyos.git";
    };

    /*
      We use the created releases, and not the tags, for the update script as nix-update loads releases.atom
      that contains both. Sometimes upstream pushes the tags but the Github releases don't get created due to
      CI errors. Last time this happened was on 8-33, where a tag was created but no releases were created.
      As of 2024-03-13, there have been no announcements indicating that the CI has been fixed, and thus
      we avoid nix-update-script and use our own update script instead.
      See: <https://github.com/NixOS/nixpkgs/pull/294532#issuecomment-1987359650>
    */
    # passthru.updateScript = writeScript "update-proton-ge" ''
    #   #!/usr/bin/env nix-shell
    #   #!nix-shell -i bash -p curl jq common-updater-scripts
    #   repo="https://api.github.com/repos/CachyOS/proton-cachyos/releases"
    #   version="$(curl -sL "$repo" | jq 'map(select(.prerelease == false)) | .[0].tag_name' --raw-output)"
    #   update-source-version proton-cachyos "$version"
    # '';

    meta = {
      description = ''
        Compatibility tool for Steam Play based on Wine and additional components.

        (This is intended for use in the `programs.steam.extraCompatPackages` option only.)
      '';
      homepage = "https://github.com/CachyOS/proton-cachyos";
      changelog = "https://github.com/CachyOS/proton-cachyos/releases/tag/cachyos-${finalAttrs.version}-slr";
      license = lib.licenses.bsd3;
      maintainers = [
        {
          email = "vgrechannik@gmail.com";
          name = "Vladislav Grechannik";
          github = "VlaDexa";
          githubId = 52157081;
        }
      ];
      platforms = [
        "x86_64-linux"
        # once again, I can't test if this works so fix issues yourself
        "aarch64-linux"
      ];
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    };
  }
)
