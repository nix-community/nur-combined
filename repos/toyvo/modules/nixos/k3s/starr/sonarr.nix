# Sonarr in k3s (one app of the starr stack; ../starr.nix imports all apps).
# Single writer: enable ONLY on nas. See ../storage.nix for why.
{
  config,
  homelab,
  lib,
  ...
}:
let
  cfg = config.nixcfg.k3sStarr;
  middlewaresLib = import ../traefik-middlewares.nix { inherit lib; };
  # Router middleware annotation for the app's Ingress, driven by its
  # homelab flags (same selection as the edge IngressRoutes).
  ingressAnnotations = svc: {
    "traefik.ingress.kubernetes.io/router.middlewares" = middlewaresLib.ingressMiddlewareAnnotation svc;
  };
  # nixpkgs ids.uids/gids.sonarr = 274; pinned to match existing ownership.
  sonarrImage = "lscr.io/linuxserver/sonarr:4.0.20.3014-ls329";
  sonarrPort = 8989;
in
{
  options.nixcfg.k3sStarr.sonarr.enable = lib.mkEnableOption "Sonarr in k3s (second starr migration)";

  config = lib.mkIf cfg.sonarr.enable {
    assertions = [
      {
        assertion = config.nixcfg.k3s.enable && config.nixcfg.k3s.role == "server";
        message = "nixcfg.k3sStarr: starr manifests must live on a server (nas), never an agent.";
      }
    ];

    services.k3s.manifests = {
      "sonarr-media-pvc.yaml".content = {
        apiVersion = "v1";
        kind = "PersistentVolumeClaim";
        metadata = {
          name = "sonarr-media";
        };
        spec = {
          accessModes = [ "ReadWriteMany" ];
          storageClassName = "nfs-pool";
          resources.requests.storage = "100Gi";
        };
      };
      "sonarr-statefulset.yaml".content = {
        apiVersion = "apps/v1";
        kind = "StatefulSet";
        metadata = {
          name = "sonarr";
          labels.app = "sonarr";
        };
        spec = {
          serviceName = "sonarr";
          replicas = 1;
          selector.matchLabels.app = "sonarr";
          template = {
            metadata.labels.app = "sonarr";
            spec = {
              affinity.nodeAffinity.requiredDuringSchedulingIgnoredDuringExecution.nodeSelectorTerms = [
                {
                  matchExpressions = [
                    {
                      key = "kubernetes.io/hostname";
                      operator = "In";
                      values = [ "nas" ];
                    }
                  ];
                }
              ];
              containers = [
                {
                  name = "sonarr";
                  image = sonarrImage;
                  imagePullPolicy = "IfNotPresent";
                  env = [
                    {
                      name = "PUID";
                      value = "274";
                    }
                    {
                      name = "PGID";
                      value = "274";
                    }
                    {
                      name = "TZ";
                      value = "America/Chicago";
                    }
                  ];
                  ports = [ { containerPort = sonarrPort; } ];
                  resources = {
                    requests = {
                      cpu = "50m";
                      memory = "256Mi";
                    };
                    limits = {
                      cpu = "1000m";
                      memory = "2Gi";
                    };
                  };
                  volumeMounts = [
                    {
                      name = "config";
                      mountPath = "/config";
                    }
                    {
                      name = "media";
                      mountPath = "/mnt";
                    }
                  ];
                }
              ];
              volumes = [
                {
                  name = "media";
                  persistentVolumeClaim.claimName = "sonarr-media";
                }
              ];
            };
          };
          volumeClaimTemplates = [
            {
              metadata.name = "config";
              spec = {
                accessModes = [ "ReadWriteOnce" ];
                resources.requests.storage = "5Gi";
              };
            }
          ];
        };
      };
      "sonarr-service.yaml".content = {
        apiVersion = "v1";
        kind = "Service";
        metadata = {
          name = "sonarr";
        };
        spec = {
          selector.app = "sonarr";
          ports = [
            {
              port = sonarrPort;
              targetPort = sonarrPort;
            }
          ];
        };
      };
      "sonarr-ingress.yaml".content = {
        apiVersion = "networking.k8s.io/v1";
        kind = "Ingress";
        metadata = {
          name = "sonarr";
          # Same chains as the edge IngressRoutes (see traefik-middlewares.nix).
          annotations = ingressAnnotations homelab.starr.services.sonarr;
        };
        spec = {
          ingressClassName = "traefik";
          tls = [
            {
              hosts = [ "sonarr.diekvoss.net" ];
              secretName = "wildcard-tls-diekvoss-net";
            }
          ];
          rules = [
            {
              host = "sonarr.diekvoss.net";
              http.paths = [
                {
                  path = "/";
                  pathType = "Prefix";
                  backend.service = {
                    name = "sonarr";
                    port.number = sonarrPort;
                  };
                }
              ];
            }
          ];
        };
      };
    };
  };
}
