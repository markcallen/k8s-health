# Token Usage Reduction Plan

## 1. Baseline and guardrails (Day 1)
- [ ] Add per-run cost telemetry in `scripts/run-k8s-health.sh` (model, duration, output bytes, run ID).
- [ ] Define token/output budgets (hourly token ceiling and max output size).
- [ ] Capture a 3-day baseline to compare post-change results.

## 2. Reduce always-on 5-agent fanout (Day 1-2)
- [ ] Update `.opencode/agents/k8s-health.md` to run subagents conditionally.
- [ ] Keep `cluster-overview` always on.
- [ ] Gate `logs`, `cost`, and `alertmanager` behind fast prechecks.
- [ ] Add explicit skip criteria (e.g., low restart count => skip `logs` deep scan).

## 3. Use smaller models for subagents (Day 1-2)
- [ ] Keep primary orchestrator on stronger model only if needed.
- [ ] Move subagents to a smaller model tier.
- [ ] Add Helm values for separate primary/subagent model selection (e.g. `opencode.primaryModel`, `opencode.subagentModel`).

## 4. Shrink tool output before model ingestion (Day 2-3)
- [ ] Replace broad `-o json`/wide responses with filtered fields where possible.
- [ ] Cap result sets (top N pods, top N namespaces, latest N events).
- [ ] Limit findings count per subagent.
- [ ] In logs agent, reduce default `--tail` and cap pods scanned.

## 5. Remove duplicated large payloads from final JSON (Day 3)
- [ ] Change final schema to avoid embedding full raw `subagent_outputs`.
- [ ] Keep concise subagent summaries plus evidence/reference IDs.
- [ ] Add debug switch `debug.includeRawSubagentOutput` (default `false`) for troubleshooting.

## 6. Split scan profiles by cadence (Day 3-4)
- [ ] Keep hourly CronJob lightweight (overview + critical signals).
- [ ] Add daily deep-scan job for heavier checks (cost/misconfig/log deep analysis).
- [ ] Introduce separate schedule values for fast vs full profiles.

## 7. Prompt hardening for concise output (Day 4)
- [ ] Tighten agent prompts with strict max findings per category.
- [ ] Require short evidence strings.
- [ ] Remove repetitive context from prompt instructions.

## 8. RBAC/log scope guard (Day 4)
- [ ] Set `rbac.allowPodLogs` default to `false` unless explicitly required.
- [ ] Document how enabling log access affects token usage and run cost.

## 9. Validation and rollout (Day 5)
- [ ] Run `helm lint ./k8s-health-opencode`.
- [ ] Render manifests with `helm template` and review diffs.
- [ ] Compare before/after token and output metrics.
- [ ] Verify no regressions in high-priority findings.

## Expected Outcome
- [ ] Target at least 50% token reduction per run from combined changes:
  - conditional subagent execution,
  - smaller subagent models,
  - output/schema size reductions.
