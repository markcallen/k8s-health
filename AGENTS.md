# Repository Guidelines

## Project Structure & Module Organization
- `k8s-health-opencode/`: Helm chart for deploying the hourly health CronJob.
- `k8s-health-opencode/templates/`: Kubernetes manifests (`cronjob.yaml`, RBAC, ServiceAccount, Secret, Namespace).
- `k8s-health-opencode/values.yaml`: primary configuration surface (image, schedule, model, RBAC, resources).
- `scripts/run-k8s-health.sh`: runtime entry script that invokes `opencode` and normalizes JSON output.
- `.opencode/`: agent definitions used by the orchestrator/subagents.
- `Dockerfile`: runtime image with `opencode`, `kubectl`, and script assets.

## Build, Test, and Development Commands
- `docker build -t <registry>/k8s-opencode-health:<tag> .`: build runtime image.
- `docker push <registry>/k8s-opencode-health:<tag>`: publish image used by the chart.
- `helm lint ./k8s-health-opencode`: validate chart syntax and values usage.
- `helm template k8s-health ./k8s-health-opencode`: render manifests locally for review.
- `helm install k8s-health ./k8s-health-opencode --set image.repository=<repo> --set image.tag=<tag> --set openai.existingSecretName=openai-api`: install.
- `kubectl -n k8s-health logs job/<job-name>`: inspect latest run output.

## Coding Style & Naming Conventions
- Shell scripts: Bash with `set -euo pipefail`; prefer uppercase env vars (`AGENT`, `MODEL`).
- YAML/Helm: two-space indentation; keep value keys lowercase camelCase as in `values.yaml` (`existingSecretName`, `allowPodLogs`).
- Templates should reference configurable values, not hardcoded cluster-specific names.
- Keep JSON-producing paths deterministic; avoid extra stdout noise in runtime scripts.

## Testing Guidelines
- No dedicated automated test suite exists yet.
- Minimum validation before PR:
  - `helm lint ./k8s-health-opencode`
  - `helm template k8s-health ./k8s-health-opencode >/tmp/rendered.yaml`
  - Optional smoke test in a cluster by checking CronJob and Job logs.

## Commit & Pull Request Guidelines
- Git history is not available in this workspace snapshot; use Conventional Commit style for consistency (`feat:`, `fix:`, `chore:`).
- Keep commits scoped (chart, script, or image changes grouped logically).
- PRs should include:
  - purpose and operational impact,
  - values changes (especially RBAC, schedule, secret handling),
  - sample rendered diff or relevant `helm template`/`kubectl` output for behavior changes.

## Security & Configuration Tips
- Prefer `openai.existingSecretName` over inline secrets.
- Keep RBAC read-only; enable `rbac.allowPodLogs` only when log inspection is required.
- Pin image tags; avoid mutable tags like `latest` in production.
