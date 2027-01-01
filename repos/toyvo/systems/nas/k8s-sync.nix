# Sync Proton Pass values into k8s Secrets for the nas-hosted stacks.
#
# Each app's contract lives in k8s/<app>/secretspec.toml (provider alias
# `kube` = k8s+secret://<name>, per-provider refs pin exact entry names).
# The kube provider only PATCHES existing Secrets, so ensure existence
# with a placeholder skeleton first. Values travel stdin-only
# (get -p protonpass | set -p kube --from-file -); never argv.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  loginScript = import ../../lib/secretspec-protonpass-login.nix { inherit pkgs; };
  syncScript = pkgs.writeShellApplication {
    name = "secretspec-k8s-sync";
    runtimeInputs = [
      pkgs.kubectl
      pkgs.python3
      pkgs.coreutils
      pkgs.proton-pass-cli
    ];
    text = ''
      export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
      secretspec=${config.services.secretspec.effectivePackage}/bin/secretspec
      repo_dir="''${SECRETSPEC_SYNC_REPO_DIR:-/home/toyvo/nixcfg}"
      status=0
      for app in authentik homepage immich monitoring nextcloud office qbittorrent; do
        toml="$repo_dir/k8s/$app/secretspec.toml"
        if [ ! -f "$toml" ]; then
          echo "sync: missing $toml" >&2
          continue
        fi
        read -r secret ns keys <<<"$(python3 - "$toml" <<'PYEOF'
      import sys, tomllib
      d = tomllib.load(open(sys.argv[1], 'rb'))
      rest = d['providers']['kube'].split('://', 1)[1]
      ns, name = rest.split('@', 1) if '@' in rest else ('default', rest)
      print(name, ns, ' '.join(d['profiles']['default'].keys()))
      PYEOF
        )"
        if [ "''${SECRETSPEC_SYNC_DRY_RUN:-}" = 1 ]; then
          for k in $keys; do echo "would sync $app $secret/$k (ns $ns)"; done
          continue
        fi
        app_status=0
        if ! kubectl get secret "$secret" -n "$ns" >/dev/null 2>&1; then
          kubectl create secret generic "$secret" -n "$ns" --from-literal=placeholder=unset --dry-run=client -o yaml | kubectl apply -n "$ns" -f - || app_status=1
        fi
        for k in $keys; do
          $secretspec -f "$toml" get "$k" -P default -p protonpass | $secretspec -f "$toml" set "$k" -P default -p kube --from-file - || app_status=1
        done
        kubectl patch secret "$secret" -n "$ns" -p '{"stringData":{"placeholder":null}}' >/dev/null 2>&1 || true
        if [ "$app_status" = 0 ]; then
          echo "sync: $app $secret done"
        else
          echo "sync: $app $secret FAILED" >&2
          status=1
        fi
      done
      exit $status
    '';
  };
in
{
  assertions = [
    {
      assertion = config.services.secretspec.enable;
      message = "secretspec-k8s-sync requires services.secretspec (kubernetes-featured binary + pass session)";
    }
  ];

  systemd.services.secretspec-k8s-sync = {
    description = "Sync Proton Pass secrets into k8s Secrets";
    after = [
      "k3s.service"
      "secretspec.service"
    ];
    wants = [
      "k3s.service"
      "secretspec.service"
    ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${syncScript}/bin/secretspec-k8s-sync";
      ExecStartPre = toString loginScript;
      Environment = [
        "PROTON_PASS_KEY_PROVIDER=fs"
        "PROTON_PASS_SESSION_DIR=/var/lib/secretspec/pass-session"
        "HOME=/var/lib/secretspec/home"
        "KUBECONFIG=/etc/rancher/k3s/k3s.yaml"
        "SECRETSPEC_PROTONPASS_CLI_PATH=${pkgs.proton-pass-cli}/bin/pass-cli"
      ];
      ReadWritePaths = [
        "/var/lib/secretspec/pass-session"
        "/var/lib/secretspec/home"
      ];
      PrivateTmp = true;
    };
  };

  systemd.timers.secretspec-k8s-sync = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      Unit = "secretspec-k8s-sync.service";
      OnBootSec = "5m";
      OnUnitActiveSec = "1h";
    };
  };
}
