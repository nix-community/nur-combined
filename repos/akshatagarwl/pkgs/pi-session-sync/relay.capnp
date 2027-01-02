# The plugin's relay (service/worker.js) on workerd instead of Cloudflare.
# What it stores is encrypted by the two Pis; TOKEN only lets them in.
using Workerd = import "/workerd/workerd.capnp";

const config :Workerd.Config = (
  services = [
    (name = "relay", worker = .relay),
    (name = "data", disk = (writable = true)),
    # Replaces workerd's own, which needs CA certificates: the relay calls nobody.
    (name = "internet", network = (allow = [])),
  ],
  sockets = [(name = "http", http = (), service = "relay")],
);

const relay :Workerd.Worker = (
  modules = [(name = "worker.js", esModule = embed "worker.js")],
  compatibilityDate = "2026-12-01",
  bindings = [
    (name = "TOKEN", fromEnvironment = "TOKEN"),
    (name = "STREAMS", durableObjectNamespace = "StreamStore"),
  ],
  durableObjectNamespaces = [
    (className = "StreamStore", uniqueKey = "pi-session-sync", enableSql = true),
  ],
  durableObjectStorage = (localDisk = "data"),
);
