---
name: mle-workflow
description: Production machine-learning engineering workflow for data contracts, reproducible training, model evaluation, deployment, monitoring, and rollback. Use when building, reviewing, or hardening ML systems beyond one-off notebooks.
---

# Machine Learning Engineering Workflow

Turn model work into contracts, evidence, and a reversible rollout. Use only the parts that fit: not every system has labels, online serving, a feature store, or A/B tests. When something is unknown, say so; do not fill it with an assumption.

## Before model code: the iteration note

Write this in the PR or experiment report, short enough that someone can challenge it:

```text
Decision the model changes, and who owns it:
Success metric, guardrails, and the "do not ship" threshold:
Mistakes: which are unacceptable, which are cheap, who pays for them:
Labels: definition, timestamp, delay, known noise:
Data snapshot and split policy:
Baseline and current production model:
Hypothesis: why this signal should separate the outcomes, and what would disprove it:
Eval slices:
Fallback and rollback:
```

## Data contract

- Define the entity grain, the key, the label timestamp, and how late labels arrive.
- Join features as of prediction time. A feature that is not available then, or that is joined with later data, is leakage: remove it.
- Split by time or by entity when rows are related. A random split leaks the future.
- Record the dataset version, code SHA, config, and seed with every artifact.
- Keep PII out of artifacts and logs.

## Evaluation

- Choose the metric from the cost of each mistake, and say which mistake it makes more likely.
- Compare with a simple baseline and with production, per slice. An average gain can hide a cohort that got worse.
- Set the promotion gates before training ends, and check them in code. A missing metric fails the gate.
- Do not tune a threshold repeatedly on the test set.
- Repeat a noisy run, and report the spread.

## Error analysis

After each run, group the mistakes by shared traits and trace each group to one cause: labels, features, threshold, a data or serving bug, or an ambiguous product rule. Turn an important mistake into a regression test or an eval slice. Add model capacity only when this shows that capacity is the problem.

## Serving

- Training and inference share one transformation, or a test proves that they are equivalent.
- The service rejects invalid or stale features, and has a timeout and a fallback.
- Predictions log the model version and an ID that later labels can join.
- Roll out with shadow traffic or a canary. Rollback switches to the previous artifact and config; it does not need a retrain.

## After launch

Monitor feature nulls, ranges, and freshness; prediction drift; label arrival; delayed quality; and the business guardrail. Each alert has an owner. Uptime alone does not show that the model still works.
