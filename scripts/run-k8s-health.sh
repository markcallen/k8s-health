#!/usr/bin/env bash
set -euo pipefail

AGENT="${AGENT:-k8s-health}"
MODEL="${MODEL:-openai/gpt-5.2}"
ATTACH_URL="${ATTACH_URL:-}" # e.g. http://localhost:4096 if using `opencode serve`
TITLE="${TITLE:-k8s-health-$(date -u +%Y%m%dT%H%M%SZ)}"

PROMPT=${1:-"Run the full Kubernetes health sweep now. Return ONLY the final consolidated JSON."}

args=(run
  --agent "$AGENT"
  --model "$MODEL"
  --format default
  --title "$TITLE"
  "$PROMPT"
)

if [[ -n "$ATTACH_URL" ]]; then
  args=(run
    --attach "$ATTACH_URL"
    --agent "$AGENT"
    --model "$MODEL"
    --format default
    --title "$TITLE"
    "$PROMPT"
  )
fi

out="$(opencode "${args[@]}")"

# If the agent followed instructions, output is pure JSON.
if command -v jq >/dev/null 2>&1; then
  printf "%s\n" "$out" | jq .
else
  printf "%s\n" "$out"
fi
