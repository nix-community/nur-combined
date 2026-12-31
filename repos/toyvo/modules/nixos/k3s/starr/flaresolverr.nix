# Flaresolverr in k3s (one app of the starr stack; ../starr.nix imports all apps).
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
  # No linuxserver build; official image, pinned and hub-verified. Stateless: no PUID/PGID, no volumes.
  flaresolverrImage = "flaresolverr/flaresolverr:v3.5.2";
  flaresolverrPort = 8191;
in
{
  options.nixcfg.k3sStarr.flaresolverr.enable =
    lib.mkEnableOption "FlareSolverr in k3s (stateless solver for prowlarr)";

  config = lib.mkIf cfg.flaresolverr.enable {
    assertions = [
      {
        assertion = config.nixcfg.k3s.enable && config.nixcfg.k3s.role == "server";
        message = "nixcfg.k3sStarr: starr manifests must live on a server (nas), never an agent.";
      }
    ];

    services.k3s.manifests = {
      "flaresolverr-statefulset.yaml".content = {
        apiVersion = "apps/v1";
        kind = "StatefulSet";
        metadata = {
          name = "flaresolverr";
          labels.app = "flaresolverr";
        };
        spec = {
          serviceName = "flaresolverr";
          replicas = 1;
          selector.matchLabels.app = "flaresolverr";
          template = {
            metadata.labels.app = "flaresolverr";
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
                  name = "flaresolverr";
                  image = flaresolverrImage;
                  imagePullPolicy = "IfNotPresent";
                  env = [
                    {
                      name = "TZ";
                      value = "America/Chicago";
                    }
                  ];
                  ports = [ { containerPort = flaresolverrPort; } ];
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
                }
              ];
            };
          };
        };
      };
      "flaresolverr-service.yaml".content = {
        apiVersion = "v1";
        kind = "Service";
        metadata = {
          name = "flaresolverr";
        };
        spec = {
          selector.app = "flaresolverr";
          ports = [
            {
              port = flaresolverrPort;
              targetPort = flaresolverrPort;
            }
          ];
        };
      };
      "flaresolverr-ingress.yaml".content = {
        apiVersion = "networking.k8s.io/v1";
        kind = "Ingress";
        metadata = {
          name = "flaresolverr";
          # Same chains as the edge IngressRoutes (see traefik-middlewares.nix).
          annotations = ingressAnnotations homelab.starr.services.flaresolverr;
        };
        spec = {
          ingressClassName = "traefik";
          tls = [
            {
              hosts = [ "flaresolverr.diekvoss.net" ];
              secretName = "wildcard-tls-diekvoss-net";
            }
          ];
          rules = [
            {
              host = "flaresolverr.diekvoss.net";
              http.paths = [
                {
                  path = "/";
                  pathType = "Prefix";
                  backend.service = {
                    name = "flaresolverr";
                    port.number = flaresolverrPort;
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
