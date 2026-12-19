# Review Lenses

- **Correctness** — always active: requirements, state transitions, boundaries, failure behavior, concurrency, compatibility, and regressions.
- **Security** — trust boundaries, authn/authz, input, secrets, sensitive data, injection, dependencies, and abuse paths.
- **Architecture** — ownership, coupling, public contracts, migration path, and reversibility.
- **Performance** — demonstrated hot paths, algorithmic growth, queries, allocations, network calls, contention, and resource cleanup.
- **Errors** — propagation, recovery, partial state, observability, retries, and user-safe messages. Where work spans processes, restarts or several steps (installers, updaters, migrations, deploy scripts): the process killed, power lost, or the OS or service manager failing at each step, and whether the system recovers with no person; and a fault of the environment (missing tool, timeout, denied access, slow start) recorded for good as the input's or the version's fault.
- **Types** — contract accuracy, unsafe assertions or suppression, nullability, serialization, and generated boundaries.
- **Tests** — meaningful regression coverage, failure and edge paths, flakiness, and missing integration or real-surface proof, including a kill or restart at each step of multi-step work.
- **Simplify** — unnecessary abstraction, duplication, dependency, indirection, or code that can be removed without reducing required behavior.
- **Clean code** — what the `clean-code` rule should have prevented: names that need decoding, functions doing more than one thing, nested or inverted control flow, duplication, magic values, swallowed errors, what-comments, dead or debug code, and test code with the same faults.

Choose lenses from concrete risk, not language dogma or a mandatory panel.
