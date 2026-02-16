# Product Requirements Document (PRD)

## Product
**k8s-health-opencode**: An hourly Kubernetes health auditor that runs in-cluster and emits one actionable JSON remediation plan per run.

## Problem Statement
Kubernetes platform teams often rely on fragmented checks (node health, alerts, costs, logs, and misconfigurations) across multiple tools. This increases MTTR and causes inconsistent triage quality. Teams need one scheduled, low-friction, machine-readable health report that consolidates findings and recommended actions.

## Goals
- Produce a single valid JSON health report per scheduled run.
- Detect reliability, security, and cost issues with read-only Kubernetes access.
- Make outputs directly ingestible by log pipelines and automation workflows.
- Deploy with minimal setup through Helm.

## Non-Goals
- Automatic remediation or write access to cluster resources.
- Real-time streaming alert correlation.
- Full cost accounting parity with cloud billing systems.

## Target Users
- Platform/SRE teams operating Kubernetes clusters.
- Security and FinOps stakeholders consuming prioritized findings.
- Engineering teams needing actionable, command-level remediation guidance.

## Current Architecture
- **Execution**: Kubernetes `CronJob` (`k8s-health-opencode/templates/cronjob.yaml`) runs hourly.
- **Runtime**: Container image bundles `opencode`, `kubectl`, agents, and `scripts/run-k8s-health.sh`.
- **Analysis model**: Primary orchestrator agent invokes five subagents: cluster overview, alertmanager, cost, misconfig, logs.
- **Output**: Consolidated JSON printed to job logs.
- **Deployment**: Helm chart with optional namespace/secret creation and read-only RBAC.

## Functional Requirements
1. The job must run on schedule and complete within configured backoff/retry policy.
2. Output must be strict valid JSON matching orchestrator schema.
3. The system must return degraded-but-valid output when checks fail (insufficient access, missing CRDs, command errors).
4. Deployment must support either:
   - existing API key secret, or
   - chart-managed secret creation.
5. RBAC must remain read-only and optionally include pod log access.
6. Operators must be able to override model, schedule, image tag, and namespace via Helm values.

## Non-Functional Requirements
- Reliability: at least 99% successful CronJob executions per 30-day window.
- Security: no secrets in logs; no cluster write permissions.
- Operability: rendered manifests pass `helm lint`; jobs provide debuggable failure output.
- Compatibility: support mainstream Kubernetes versions targeted by bundled `kubectl`.

## Success Metrics
- Job success rate.
- Percentage of runs producing valid JSON.
- Median time from run completion to triage action.
- Percentage of high-priority findings with explicit owner and command guidance.

## MVP Scope
- Scheduled health sweep with five subagents.
- Consolidated action plan with priorities, risk rationale, and suggested commands.
- Helm-based install with secret and RBAC options.

## Risks and Mitigations
- **LLM output drift**: enforce JSON validation in runtime and mark degraded on parse failures.
- **Cluster variance**: handle missing APIs/CRDs gracefully with explicit evidence fields.
- **Token/cost growth**: cap log sampling and maintain bounded command outputs.
- **Credential misconfiguration**: provide preflight validation and clear startup errors.

## Roadmap
### Phase 1 (Stabilize)
- Add install-time guards for API key secret configuration.
- Add runtime JSON schema validation and explicit failure reasons.
- Add local CI checks (`helm lint`, `helm template`).

### Phase 2 (Operate)
- Add optional output sink integrations (Loki/CloudWatch/ELK shipping examples).
- Add run metadata labels/annotations for easier observability.
- Add documented SLO and operational runbook.

### Phase 3 (Expand)
- Add provider-specific enrichment (EKS/GKE/AKS context).
- Add configurable policy profiles (security-focused, cost-focused, reliability-focused).

## Open Questions
- Should failed JSON parsing fail the job or emit fallback machine-readable error JSON?
- What Kubernetes version range is officially supported?
- Do we need tenant-level scoping (namespace allowlist) for multi-tenant clusters?
