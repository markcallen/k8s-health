# k8s-health-opencode

Runs an hourly Kubernetes health sweep using OpenCode agents and outputs a consolidated actionable JSON plan to job logs.

## What you get
- OpenCode agents under `.opencode/agents/`:
  - `k8s-health` (orchestrator)
  - cluster overview, alertmanager, cost, misconfig, logs (subagents)
- A Helm chart under `k8s-health-opencode/` that installs:
  - Namespace (optional)
  - Secret (optional) or references an existing Secret
  - ServiceAccount + ClusterRole + ClusterRoleBinding (read-only)
  - CronJob scheduled hourly by default
- A Dockerfile to build the runner image that includes:
  - opencode CLI
  - kubectl
  - your agents + runner script

## Build and push the image
```bash
docker build -t your-registry/k8s-opencode-health:0.1.0 .
docker push your-registry/k8s-opencode-health:0.1.0
```

## Create the OpenAI key secret (recommended)
```bash
kubectl create namespace k8s-health
kubectl -n k8s-health create secret generic openai-api --from-literal=OPENAI_API_KEY="sk-..."
```

## Install with Helm (using existing secret)
```bash
helm install k8s-health ./k8s-health-opencode \
  --set image.repository=your-registry/k8s-opencode-health \
  --set image.tag=0.1.0 \
  --set openai.existingSecretName=openai-api
```

## Check the latest run
```bash
kubectl -n k8s-health get cronjob
kubectl -n k8s-health get jobs --sort-by=.metadata.creationTimestamp
kubectl -n k8s-health logs job/<most-recent-job-name>
```

## Notes
- RBAC is read-only. The logs subagent requires `pods/log`. Disable via `--set rbac.allowPodLogs=false`.
- Output is JSON only and is best shipped to centralized logs (Loki/CloudWatch/ELK).
