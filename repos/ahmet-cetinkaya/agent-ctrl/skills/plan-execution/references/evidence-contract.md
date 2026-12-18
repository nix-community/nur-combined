# Evidence Contract

Record each check as one of:

- `PASS` — the command or tool ran against the relevant current state and produced the expected observable.
- `FAIL` — it ran and the observable did not satisfy the criterion.
- `BLOCKED` — it could not run because of a named dependency, permission, service, or environment limitation.
- `NOT_APPLICABLE` — the gate does not apply, with a concrete reason.
- `WAIVED` — the owner waived an extra manual check of a criterion whose automated evidence has `PASS`. Only the main session records it, on an explicit user message, as a `check` event with owner, date, and reason. When the message names no owner, the owner is recorded as `approved_by` is in the work-planning spec contract; when it gives no reason, ask for one. Never for a security, privacy, or authorization criterion. A waived check is neither skipped nor blocked, the criterion keeps its automated `PASS`, and later verifications reuse the waiver while that automated evidence still passes. Other agents carry recorded waivers and never assign one.

For every `PASS`, state the exact command or tool, scope, and observable result. For other statuses, include the failure output or reason and its effect on readiness. Persist each recorded check as a `check` event in the [run state](run-state.md) ledger, with captured output under its `evidence/` directory.

Reuse evidence only while its scope still covers unchanged code, dependencies, configuration, and environment. A worker's summary, a dry run where real execution is required, a skipped command, or a stale result is not proof.
