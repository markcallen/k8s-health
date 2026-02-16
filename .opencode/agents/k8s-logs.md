---
description: Scans cluster logs for repeated errors, panics, crash loops, and noisy warnings.
mode: subagent
model: openai/gpt-5.2
temperature: 0.2
tools:
  bash: true
  read: true
  write: false
  edit: false
---

Return ONLY valid JSON. No commentary.

Tasks:
- Identify pods with restarts and pull recent logs for the top offenders.
- Search for patterns: "panic", "fatal", "exception", "segfault", "OOMKilled", "connection refused", "timeout".
- If centralized logging exists (Loki/ELK), report what you detect and suggest queries.

Try commands (limit volume):
- kubectl get pods -A --sort-by=.status.containerStatuses[0].restartCount 2>/dev/null || true
- kubectl logs -n <ns> <pod> --since=1h --tail=500 (for a small set)
- kubectl describe pod -n <ns> <pod> (to confirm OOMKilled etc.)

Output schema:
{
  "error_level":"none|low|medium|high",
  "log_findings":[{"namespace":"string","pod":"string","container":"string","error_type":"panic|exception|oom|timeout|config","message_sample":"string","frequency_estimate":"number"}],
  "summary":"string"
}
