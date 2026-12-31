# Prowlarr in k3s (one app of the starr stack; ../starr.nix imports all apps).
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
  # linuxserver.io images honor PUID/PGID; pinned to match the existing
  # state dir ownership (ids.uids/gids.prowlarr = 351).
  prowlarrImage = "lscr.io/linuxserver/prowlarr:2.6.5.5623-ls165";
  prowlarrPort = 9696;
in
{
  options.nixcfg.k3sStarr.prowlarr.enable =
    lib.mkEnableOption "Prowlarr in k3s (first starr migration)";

  config = lib.mkIf cfg.prowlarr.enable {
    assertions = [
      {
        assertion = config.nixcfg.k3s.enable && config.nixcfg.k3s.role == "server";
        message = "nixcfg.k3sStarr: starr manifests must live on a server (nas), never an agent.";
      }
    ];

    services.k3s.manifests = {
      "prowlarr-statefulset.yaml".content = {
        apiVersion = "apps/v1";
        kind = "StatefulSet";
        metadata = {
          name = "prowlarr";
          labels.app = "prowlarr";
        };
        spec = {
          serviceName = "prowlarr";
          replicas = 1;
          selector.matchLabels.app = "prowlarr";
          template = {
            metadata.labels.app = "prowlarr";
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
                  name = "prowlarr";
                  image = prowlarrImage;
                  imagePullPolicy = "IfNotPresent";
                  env = [
                    {
                      name = "PUID";
                      value = "351";
                    }
                    {
                      name = "PGID";
                      value = "351";
                    }
                    {
                      name = "TZ";
                      value = "America/Chicago";
                    }
                  ];
                  ports = [ { containerPort = prowlarrPort; } ];
                  resources = {
                    requests = {
                      cpu = "50m";
                      memory = "128Mi";
                    };
                    limits = {
                      cpu = "1000m";
                      memory = "1Gi";
                    };
                  };
                  volumeMounts = [
                    {
                      name = "config";
                      mountPath = "/config";
                    }
                  ];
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
      "prowlarr-service.yaml".content = {
        apiVersion = "v1";
        kind = "Service";
        metadata = {
          name = "prowlarr";
        };
        spec = {
          selector.app = "prowlarr";
          ports = [
            {
              port = prowlarrPort;
              targetPort = prowlarrPort;
            }
          ];
        };
      };
      "prowlarr-ingress.yaml".content = {
        apiVersion = "networking.k8s.io/v1";
        kind = "Ingress";
        metadata = {
          name = "prowlarr";
          # Same chains as the edge IngressRoutes (see traefik-middlewares.nix).
          annotations = ingressAnnotations homelab.starr.services.prowlarr;
        };
        spec = {
          ingressClassName = "traefik";
          tls = [
            {
              hosts = [ "prowlarr.diekvoss.net" ];
              secretName = "wildcard-tls-diekvoss-net";
            }
          ];
          rules = [
            {
              host = "prowlarr.diekvoss.net";
              http.paths = [
                {
                  path = "/";
                  pathType = "Prefix";
                  backend.service = {
                    name = "prowlarr";
                    port.number = prowlarrPort;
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
