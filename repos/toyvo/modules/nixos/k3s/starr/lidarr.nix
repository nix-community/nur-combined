# Lidarr in k3s (one app of the starr stack; ../starr.nix imports all apps).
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
  # nixpkgs ids.uids/gids.lidarr = 306; pinned to match existing ownership.
  lidarrImage = "lscr.io/linuxserver/lidarr:3.1.6.5079-ls46";
  lidarrPort = 8686;
in
{
  options.nixcfg.k3sStarr.lidarr.enable = lib.mkEnableOption "Lidarr in k3s (third starr migration)";

  config = lib.mkIf cfg.lidarr.enable {
    assertions = [
      {
        assertion = config.nixcfg.k3s.enable && config.nixcfg.k3s.role == "server";
        message = "nixcfg.k3sStarr: starr manifests must live on a server (nas), never an agent.";
      }
    ];

    services.k3s.manifests = {
      "lidarr-media-pvc.yaml".content = {
        apiVersion = "v1";
        kind = "PersistentVolumeClaim";
        metadata = {
          name = "lidarr-media";
        };
        spec = {
          accessModes = [ "ReadWriteMany" ];
          storageClassName = "nfs-pool";
          resources.requests.storage = "100Gi";
        };
      };
      "lidarr-statefulset.yaml".content = {
        apiVersion = "apps/v1";
        kind = "StatefulSet";
        metadata = {
          name = "lidarr";
          labels.app = "lidarr";
        };
        spec = {
          serviceName = "lidarr";
          replicas = 1;
          selector.matchLabels.app = "lidarr";
          template = {
            metadata.labels.app = "lidarr";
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
                  name = "lidarr";
                  image = lidarrImage;
                  imagePullPolicy = "IfNotPresent";
                  env = [
                    {
                      name = "PUID";
                      value = "306";
                    }
                    {
                      name = "PGID";
                      value = "306";
                    }
                    {
                      name = "TZ";
                      value = "America/Chicago";
                    }
                  ];
                  ports = [ { containerPort = lidarrPort; } ];
                  resources = {
                    requests = {
                      cpu = "50m";
                      memory = "128Mi";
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
                  persistentVolumeClaim.claimName = "lidarr-media";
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
      "lidarr-service.yaml".content = {
        apiVersion = "v1";
        kind = "Service";
        metadata = {
          name = "lidarr";
        };
        spec = {
          selector.app = "lidarr";
          ports = [
            {
              port = lidarrPort;
              targetPort = lidarrPort;
            }
          ];
        };
      };
      "lidarr-ingress.yaml".content = {
        apiVersion = "networking.k8s.io/v1";
        kind = "Ingress";
        metadata = {
          name = "lidarr";
          # Same chains as the edge IngressRoutes (see traefik-middlewares.nix).
          annotations = ingressAnnotations homelab.starr.services.lidarr;
        };
        spec = {
          ingressClassName = "traefik";
          tls = [
            {
              hosts = [ "lidarr.diekvoss.net" ];
              secretName = "wildcard-tls-diekvoss-net";
            }
          ];
          rules = [
            {
              host = "lidarr.diekvoss.net";
              http.paths = [
                {
                  path = "/";
                  pathType = "Prefix";
                  backend.service = {
                    name = "lidarr";
                    port.number = lidarrPort;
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
