# Bazarr in k3s (one app of the starr stack; ../starr.nix imports all apps).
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
  # nixpkgs ids.uids/gids.bazarr = 350; pinned to match existing ownership.
  bazarrImage = "lscr.io/linuxserver/bazarr:v1.6.2-ls369";
  bazarrPort = 6767;
in
{
  options.nixcfg.k3sStarr.bazarr.enable = lib.mkEnableOption "Bazarr in k3s (sixth starr migration)";

  config = lib.mkIf cfg.bazarr.enable {
    assertions = [
      {
        assertion = config.nixcfg.k3s.enable && config.nixcfg.k3s.role == "server";
        message = "nixcfg.k3sStarr: starr manifests must live on a server (nas), never an agent.";
      }
    ];

    services.k3s.manifests = {
      "bazarr-media-pvc.yaml".content = {
        apiVersion = "v1";
        kind = "PersistentVolumeClaim";
        metadata = {
          name = "bazarr-media";
        };
        spec = {
          accessModes = [ "ReadWriteMany" ];
          storageClassName = "nfs-pool";
          resources.requests.storage = "100Gi";
        };
      };
      "bazarr-statefulset.yaml".content = {
        apiVersion = "apps/v1";
        kind = "StatefulSet";
        metadata = {
          name = "bazarr";
          labels.app = "bazarr";
        };
        spec = {
          serviceName = "bazarr";
          replicas = 1;
          selector.matchLabels.app = "bazarr";
          template = {
            metadata.labels.app = "bazarr";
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
                  name = "bazarr";
                  image = bazarrImage;
                  imagePullPolicy = "IfNotPresent";
                  env = [
                    {
                      name = "PUID";
                      value = "350";
                    }
                    {
                      name = "PGID";
                      value = "350";
                    }
                    {
                      name = "TZ";
                      value = "America/Chicago";
                    }
                  ];
                  ports = [ { containerPort = bazarrPort; } ];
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
                  persistentVolumeClaim.claimName = "bazarr-media";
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
      "bazarr-service.yaml".content = {
        apiVersion = "v1";
        kind = "Service";
        metadata = {
          name = "bazarr";
        };
        spec = {
          selector.app = "bazarr";
          ports = [
            {
              port = bazarrPort;
              targetPort = bazarrPort;
            }
          ];
        };
      };
      "bazarr-ingress.yaml".content = {
        apiVersion = "networking.k8s.io/v1";
        kind = "Ingress";
        metadata = {
          name = "bazarr";
          # Same chains as the edge IngressRoutes (see traefik-middlewares.nix).
          annotations = ingressAnnotations homelab.starr.services.bazarr;
        };
        spec = {
          ingressClassName = "traefik";
          tls = [
            {
              hosts = [ "bazarr.diekvoss.net" ];
              secretName = "wildcard-tls-diekvoss-net";
            }
          ];
          rules = [
            {
              host = "bazarr.diekvoss.net";
              http.paths = [
                {
                  path = "/";
                  pathType = "Prefix";
                  backend.service = {
                    name = "bazarr";
                    port.number = bazarrPort;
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
