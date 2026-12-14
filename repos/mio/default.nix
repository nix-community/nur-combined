# This file describes your repository contents.
# It should return a set of nix derivations
# and optionally the special attributes `lib`, `modules` and `overlays`.
# It should NOT import <nixpkgs>. Instead, you should take pkgs as an argument.
# Having pkgs default to <nixpkgs> is fine though, and it lets you use short
# commands such as:
#     nix-build -A mypackage

let
  isWindows = (builtins.currentSystem or "unknown") == "x86_64-windows";
in
if isWindows then
  # nova-nix on Windows builds one package from this set:
  #   nova-nix build default.nix -A notepad-plus-plus --store C:\nix\store
  (import ./flake-compat.nix { src = ./.; }).windowsPackages
else
  {
    pkgs ? import <nixpkgs> {
      config.allowUnfree = true;
      config.android_sdk.accept_license = true;
    },
    on-nur-search ? true,
    inputs ? { },
  }:
  with (import ./private.nix { inherit pkgs; });
  let
    packages = import ./packages.nix { inherit pkgs on-nur-search inputs; };
    base = {
      # The `lib`, `modules`, and `overlays` names are special
      lib = import ./lib { inherit pkgs; }; # functions
      modules = import ./modules; # NixOS modules
      nixosModules = import ./modules;
      homeModules = import ./home-modules; # Home Manager modules
      overlays = import ./overlays; # nixpkgs overlays
    }
    // packages
    // rec {
      __fetch =
        builtins.warn
          ''
            YOU SHALL NOT OPERATE OR INTERACT WITH THIS WHICH IS NOT EXPECTED TO BE USED. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
            IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
            FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
            AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
            LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
            OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
            SOFTWARE.''
          import
          ./packages.nix
          {
            inherit pkgs inputs;
            on-nur-search = false;
            fetchMode = true;
          };
      aria2_patched = packages.aria2_patched;
      aria2-wrapped = pkgs.callPackage ./by-name/ar/aria2-wrapped/package.nix {
        aria2 = aria2_patched;
      };
      fetchurlAria2 = pkgs.callPackage ./by-name/fe/fetchurlAria2/package.nix {
        aria2 = aria2-wrapped;
      };
      fetchtorrent-aria2 = pkgs.callPackage ./by-name/fe/fetchtorrent-aria2/package.nix {
        aria2 = aria2-wrapped;
      };
      caddy =
        let
          # Table mapping NixOS version + Caddy version + Go version to plugins hash
          # Key format: "<nixosVersion>:<caddyVersion>:<goVersion>"
          caddyPluginsHashTable = {
            "26.05:2.11.3:go1.26.3" = "sha256-0TRYdgQthch/FWqRIcbISHLUQK9UH9VUpEzN3vMeUo0=";
            "26.11:2.11.3:go1.26.3" = "sha256-0TRYdgQthch/FWqRIcbISHLUQK9UH9VUpEzN3vMeUo0=";
            "26.11:2.11.4:go1.26.3" = "sha256-gg2FrWBzumTkp77AA5faAPOQx68JzureGMignc0r1lA=";
            "26.05:2.11.4:go1.26.3" = "sha256-gg2FrWBzumTkp77AA5faAPOQx68JzureGMignc0r1lA=";
            "26.05:2.11.4:go1.26.4" = "sha256-Bv00eNLSJof+kWkLaJAPRjGzaXd/gvKoPt9fmBYG3uw=";
            "26.11:2.11.4:go1.26.4" = "sha256-Bv00eNLSJof+kWkLaJAPRjGzaXd/gvKoPt9fmBYG3uw=";
            "2.11.4:go1.26.5" = "sha256-QVKOjWXBEEQQkTJNcisiKMr2D63jjH9Gcv09aMaJkGk=";
            "2.11.4:go1.26.6" = "sha256-osGij5iuxA1hivbPLOSwVRGNLDRQDys9zMEvDFPSzAM=";
            "2.11.4:go1.26.7" = "sha256-W96s8vBrDuddi7pZ/bB+Ped21kfyxrZEqheb8Luz69o=";
            "2.11.4:go1.26.8" = "sha256-He7CJIZWCGXNfWxt5g+OSnp1zfAxlq3P484x/5E7Pt4=";
            "2.11.7:go1.26.8" = "sha256-vzszdV4bCGitOwIlypM7iBOCY1zQ6HoGK5iyBzVzODA=";
            "2.11.7:go1.26.9" = "sha256-uTLEiufQgJuyW26eLOTzl5rH8zlVVXmuRjt3s0n1FmQ=";
            "2.11.7:go1.26.10" = "sha256-NipEUMcDqSFOhqdWHcKX8hKnFX1L0ers2CQe8Ww+x1s=";
            "2.11.9:go1.27.3" = "sha256-EO/aQrRPcWBv/NQXif52oPNyfh5FjfIk6rr22Mqn9Iw=";
            "2.11.9:go1.27.4" = "sha256-8uCcePgnNj2qwPlYRoiq9pVUJctzhaDhdNE90+ZFqdE=";
          };
          nixosVersion = pkgs.lib.versions.majorMinor pkgs.lib.version;
          caddyVersion = pkgs.caddy.version;
          goVersion = pkgs.caddy.passthru.go.version;
          lookupKey = "${nixosVersion}:${caddyVersion}:go${goVersion}";
          lookup2 = "${caddyVersion}:go${goVersion}";
          pluginsHash =
            caddyPluginsHashTable.${lookupKey} or caddyPluginsHashTable.${lookup2}
              or (throw "Unknown caddy version combination: ${lookupKey}. Please update caddyPluginsHashTable in default.nix");
        in
        (goV3OverrideAttrs pkgs.caddy).withPlugins {
          # https://github.com/crowdsecurity/example-docker-compose/blob/main/caddy/Dockerfile
          # https://github.com/NixOS/nixpkgs/pull/358586
          plugins = [
            "github.com/caddy-dns/cloudflare@v0.2.4"
            "github.com/porech/caddy-maxmind-geolocation@v1.0.3"
            # "github.com/hslatman/caddy-crowdsec-bouncer/http@main"
          ];
          hash = pluginsHash;
        };
      openssh = v3override (
        (pkgs.openssh_10_2 or pkgs.openssh).overrideAttrs (old: {
          patches = (old.patches or [ ]) ++ [ ./patches/openssh.patch ];
          #doCheck = false;
        })
      );
      openssh_hpn = v3override (
        pkgs.openssh_hpn.overrideAttrs (old: {
          patches = (old.patches or [ ]) ++ [ ./patches/openssh.patch ];
        })
      );
      grub2_patched = nodarwin (
        v3overridegcc (
          pkgs.grub2.overrideAttrs (old: {
            patches = (old.patches or [ ]) ++ [ ./patches/grub-os-prober-title.patch ];
          })
        )
      );
      bees = nodarwin (v3overridegcc pkgs.bees);
      netdata = (v3override (goV3OverrideAttrs pkgs.netdata)).override { withCloudUi = true; };
      # https://gist.github.com/nstarke/baa031e0cab64a608c9bd77d73c50fc6
      ghidra_hidpi = v3override (
        pkgs.ghidra.overrideAttrs (old: {
          patches = (old.patches or [ ]) ++ [ ./patches/ghidra-ui-scale.patch ];
          # The inherited nixpkgs updater targets nixpkgs' `ghidra` attribute,
          # so it cannot update this repo's patched alias.
          passthru = (old.passthru or { }) // {
            updateScript = null;
          };
        })
      );

      cached-set =
        let
          self = import ./default.nix {
            inherit pkgs;
            inherit inputs;
            on-nur-search = false;
          };
        in
        if on-nur-search then
          { }
        else
          {
            pkgscachelinux = (
              pkgs.symlinkJoin {
                name = "pkgscachelinux";
                paths = with self; [
                  rain
                  wireguird
                  nix-software-center
                  uplink
                ];
              }
            );
            pkgscachelinuxextra = (
              pkgs.symlinkJoin {
                name = "pkgscachelinuxextra";
                paths = with self; [
                ];
              }
            );
            pkgscachecommon = (
              pkgs.symlinkJoin {
                name = "pkgscachecommon";
                paths = with self; [
                  chatbox
                  nurl_patched
                  aria2_patched
                  aria2-wrapped
                  openssh_hpn
                  caddy
                  minetest591client
                  minetest580client
                  musescore-alex
                  omnimux
                ];
              }
            );
            pkgscachex86linux = (
              pkgs.symlinkJoin {
                name = "pkgscache";
                paths = with self; [
                  notepad-plus-plus-raven
                  #newpipe
                  cb
                  beammp-launcher
                  mdbook-generate-summary
                  #betterbird
                  ghidra_hidpi
                  prismlauncher-diegiwg
                  android-translation-layer_patched
                  pake # started failing recently
                  #cider # started failing recently
                  rocksmith2tab
                  darling
                  darling_patched
                  supertuxkart-evolution
                ];
              }
            );
          };
    }
    // lib.optionalAttrs on-nur-search {
      brave-origin = null;
      cargo-kani = null;
      claude-desktop = null;
      claude-desktop-fhs = null;
      zen-browser-bin = null;
      twindesk = null;
    };
    names_patched = builtins.filter (name: pkgs.lib.hasSuffix "_patched" name) (
      builtins.attrNames base
    );
    names-patched = builtins.filter (name: pkgs.lib.hasSuffix "-patched" name) (
      builtins.attrNames base
    );
    patched =
      builtins.listToAttrs (
        map (name: {
          name = pkgs.lib.removeSuffix "_patched" name;
          value = base.${name};
        }) names_patched
      )
      // builtins.listToAttrs (
        map (name: {
          name = pkgs.lib.removeSuffix "-patched" name;
          value = base.${name};
        }) names-patched
      );
  in
  base
  // {
    inherit patched;
    lib = base.lib // {
      inherit (base) fetchurlAria2;
    };
  }
