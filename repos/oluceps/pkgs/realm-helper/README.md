# realm-helper

Small static binary that does the user-space work a realm workload cannot do
without a network route. Standard library only, `CGO_ENABLED=0`, so the same
artifact runs in a hardened systemd sandbox and inside arbitrary container
images.

```text
realm-helper bridge --target ADDRESS      socket-activated listener -> TCP address or Unix socket
realm-helper launch COMMAND [ARG...]      container entrypoint adapter
realm-helper spire-register ...           reconcile SPIRE registrations
realm-helper wait-spire-agent ...         wait for the Agent API
```

## bridge

Replaces a `systemd-socket-proxyd` instance where the target is a
workload-private loopback address (the container SOCKS adapter) — same job, one
fewer binary in the closure.

## launch

`launch` runs inside the container as the entrypoint:

- every entry of `/realm/routes.json` becomes a loopback listener that pipes to
  a mounted egress Unix socket (TCP-only clients never see the socket);
- `REALM_INGRESS_PORT`, when set, publishes `/realm/backend/http.sock` for an
  application that serves TCP but cannot create its own Unix listener;
- the real command runs as a child; the helper forwards termination signals,
  reaps orphans (it may be PID 1) and exits with the child's status.

## spire-register

Runs on the SPIRE server host as a oneshot. A new manifest triggers
reconciliation and systemd retries failures subject to the unit's start limit.
The reconciler validates its inputs, removes tracked entries omitted from the
manifest, then applies the desired registrations. A deletion is complete when
SPIRE reports that the entry was deleted or already absent.

Entry IDs are UUIDv5 of `nyaw-realm:<node>:<name>`, matching the previous Python
implementation. The reconciler records newly managed IDs before applying them,
so a restarted run can finish managing any entries SPIRE committed. Only IDs
tracked in `entries.json` are eligible for pruning.

## wait-spire-agent

Runs as `spire-agent.service`'s `ExecStartPost`. It reads `MAINPID` from systemd
and waits for the Workload API socket and a successful `spire-agent healthcheck`.
Each check has a five-second timeout. Failed checks retry after three seconds.
If the Agent exits before the API is ready, the command fails.
The unit's `TimeoutStartSec=300s` limits the total wait.

## Development

```sh
cd pkgs/realm-helper
go test -race ./...
```

The tests use Unix sockets, temporary files and local listeners to check socket
bridging, registration updates, Agent readiness, and child process exit status.
