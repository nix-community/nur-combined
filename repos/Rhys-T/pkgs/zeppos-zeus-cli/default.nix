{ buildNpmPackage, nodejs, lib, fetchurl, nix-update-script, maintainers }: let
in buildNpmPackage (finalAttrs: {
    pname = "zeppos-zeus-cli";
    version = "1.10.3";
    src = fetchurl {
        url = "https://registry.npmjs.org/@zeppos/zeus-cli/-/zeus-cli-${finalAttrs.version}.tgz";
        hash = "sha256-6djX2XptmxANTTHqmjFt44lZkRdKBtms1rP+DIHRLhI=";
    };
    npmDepsHash = "sha256-ZkFkgoNOgOUNCfAaUEYEchuW3HSPipwR96oK3lZeBKA=";
    inherit nodejs;
    patches = [
        # Without this, the usage message refers to the command as `main.js` instead of `zeus`:
        ./patches/0001-script-name.patch
        # Without this, `zeus create` copies the r--r--r-- modes from the template in the Nix store,
        # and then chokes while trying to rename files:
        ./patches/0002-writable-templates.patch
    ];
    postPatch = ''
        ln -s ${./package-lock.json} package-lock.json
    '';
    dontNpmBuild = true;
    postFixup = ''
        wrapProgram "$out/bin/zeus" \
            --prefix PATH : "${lib.makeBinPath [ nodejs ]}"
    '';
    passthru.updateScript = nix-update-script {
        extraArgs = [ "--generate-lockfile" ];
    };
    meta = {
        description = "CLI tool for developing Zepp OS smartwatch apps";
        homepage = "https://developer.zepp.com/os/develop-cli";
        license = lib.licenses.isc;
        mainProgram = "zeus";
        maintainers = [maintainers.Rhys-T];
    };
})
