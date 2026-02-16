#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage:
  ./scripts/dev-run-k8s-health.sh [--context <kubectl-context>] [--model <provider/model>] [--agent <agent-name>] [--attach-url <url>] [--title <title>] [--output-file <path>] [prompt]

Examples:
  ./scripts/dev-run-k8s-health.sh
  ./scripts/dev-run-k8s-health.sh --context kind-dev
  ./scripts/dev-run-k8s-health.sh --context prod-eks --model openai/gpt-5.2 "Run full health sweep"
  ./scripts/dev-run-k8s-health.sh --output-file /tmp/k8s-health.json
USAGE
}

timestamp_utc() {
  date +"%Y-%m-%dT%H:%M:%S%z"
}

log_step_start() {
  local step="$1"
  printf "[%s] START  %s\n" "$(timestamp_utc)" "$step" >&2
}

log_step_done() {
  local step="$1"
  local started_at="$2"
  local finished_at
  finished_at="$(date +%s)"
  printf "[%s] DONE   %s (duration=%ss)\n" "$(timestamp_utc)" "$step" "$((finished_at - started_at))" >&2
}

# Backward-compatible alias for older local copies/calls.
g_step_done() {
  log_step_done "$@"
}

require_cmd() {
  local cmd="$1"
  if ! command -v "$cmd" >/dev/null 2>&1; then
    printf "Error: required command not found: %s\n" "$cmd" >&2
    exit 1
  fi
}

required_key_for_model() {
  local model="$1"
  case "$model" in
    openai/*) echo "OPENAI_API_KEY" ;;
    anthropic/*) echo "ANTHROPIC_API_KEY" ;;
    google/*|gemini/*) echo "GOOGLE_API_KEY" ;;
    xai/*) echo "XAI_API_KEY" ;;
    mistral/*) echo "MISTRAL_API_KEY" ;;
    groq/*) echo "GROQ_API_KEY" ;;
    *) echo "" ;;
  esac
}

choose_context() {
  local -n contexts_ref=$1

  if [[ ${#contexts_ref[@]} -eq 0 ]]; then
    printf "Error: no kubectl contexts found. Configure kubeconfig first.\n" >&2
    exit 1
  fi

  if [[ ! -t 0 ]]; then
    printf "Error: --context is required in non-interactive mode. Available contexts:\n" >&2
    printf "- %s\n" "${contexts_ref[@]}" >&2
    exit 1
  fi

  printf "Select a kubectl context:\n" >&2
  local i=1
  for c in "${contexts_ref[@]}"; do
    printf "  %d) %s\n" "$i" "$c" >&2
    i=$((i + 1))
  done

  while true; do
    printf "Enter choice [1-%d]: " "${#contexts_ref[@]}" >&2
    read -r choice
    if [[ "$choice" =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= ${#contexts_ref[@]} )); then
      printf "%s" "${contexts_ref[$((choice - 1))]}"
      return 0
    fi
    printf "Invalid selection. Try again.\n" >&2
  done
}

CONTEXT=""
MODEL="${MODEL:-openai/gpt-5.2}"
AGENT="${AGENT:-k8s-health}"
ATTACH_URL="${ATTACH_URL:-}"
TITLE="${TITLE:-k8s-health-dev-$(date -u +%Y%m%dT%H%M%SZ)}"
OUTPUT_FILE="${OUTPUT_FILE:-}"
PROMPT="Run the full Kubernetes health sweep now. Return ONLY the final consolidated JSON."

while [[ $# -gt 0 ]]; do
  case "$1" in
    -c|--context)
      [[ $# -ge 2 ]] || { printf "Error: --context requires a value\n" >&2; exit 1; }
      CONTEXT="$2"
      shift 2
      ;;
    -m|--model)
      [[ $# -ge 2 ]] || { printf "Error: --model requires a value\n" >&2; exit 1; }
      MODEL="$2"
      shift 2
      ;;
    -a|--agent)
      [[ $# -ge 2 ]] || { printf "Error: --agent requires a value\n" >&2; exit 1; }
      AGENT="$2"
      shift 2
      ;;
    --attach-url)
      [[ $# -ge 2 ]] || { printf "Error: --attach-url requires a value\n" >&2; exit 1; }
      ATTACH_URL="$2"
      shift 2
      ;;
    --title)
      [[ $# -ge 2 ]] || { printf "Error: --title requires a value\n" >&2; exit 1; }
      TITLE="$2"
      shift 2
      ;;
    -o|--output-file)
      [[ $# -ge 2 ]] || { printf "Error: --output-file requires a value\n" >&2; exit 1; }
      OUTPUT_FILE="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    --)
      shift
      if [[ $# -gt 0 ]]; then
        PROMPT="$*"
      fi
      break
      ;;
    *)
      PROMPT="$*"
      break
      ;;
  esac
done

step_started="$(date +%s)"
log_step_start "Validate required commands"
require_cmd kubectl
require_cmd opencode
require_cmd jq
log_step_done "Validate required commands" "$step_started"

step_started="$(date +%s)"
log_step_start "Validate model API key environment"
key_var="$(required_key_for_model "$MODEL")"
if [[ -n "$key_var" ]] && [[ -z "${!key_var:-}" ]]; then
  printf "Error: model '%s' requires %s in your local environment.\n" "$MODEL" "$key_var" >&2
  exit 1
fi
log_step_done "Validate model API key environment" "$step_started"

step_started="$(date +%s)"
log_step_start "Load kubectl contexts"
mapfile -t contexts < <(kubectl config get-contexts -o name 2>/dev/null)
log_step_done "Load kubectl contexts" "$step_started"

if [[ -z "$CONTEXT" ]]; then
  step_started="$(date +%s)"
  log_step_start "Select kubectl context"
  CONTEXT="$(choose_context contexts)"
  log_step_done "Select kubectl context" "$step_started"
fi

step_started="$(date +%s)"
log_step_start "Validate selected context"
if ! printf '%s\n' "${contexts[@]}" | rg -x --fixed-strings "$CONTEXT" >/dev/null 2>&1; then
  printf "Error: context '%s' not found in kubeconfig.\n" "$CONTEXT" >&2
  exit 1
fi
log_step_done "Validate selected context" "$step_started"

step_started="$(date +%s)"
log_step_start "Prepare temporary kubeconfig for selected context"
TMP_KUBECONFIG="$(mktemp)"
cleanup() {
  rm -f "$TMP_KUBECONFIG"
}
trap cleanup EXIT

kubectl config view --raw --flatten > "$TMP_KUBECONFIG"
KUBECONFIG="$TMP_KUBECONFIG" kubectl config use-context "$CONTEXT" >/dev/null
log_step_done "Prepare temporary kubeconfig for selected context" "$step_started"

printf "Running agent '%s' with model '%s' on context '%s'...\n" "$AGENT" "$MODEL" "$CONTEXT" >&2

step_started="$(date +%s)"
log_step_start "Run opencode health sweep"
if [[ -n "$OUTPUT_FILE" ]]; then
  printf "Writing JSON output to '%s'\n" "$OUTPUT_FILE" >&2
  mkdir -p "$(dirname "$OUTPUT_FILE")"
  KUBECONFIG="$TMP_KUBECONFIG" \
  AGENT="$AGENT" \
  MODEL="$MODEL" \
  ATTACH_URL="$ATTACH_URL" \
  TITLE="$TITLE" \
  ./scripts/run-k8s-health.sh "$PROMPT" | tee "$OUTPUT_FILE"
else
  KUBECONFIG="$TMP_KUBECONFIG" \
  AGENT="$AGENT" \
  MODEL="$MODEL" \
  ATTACH_URL="$ATTACH_URL" \
  TITLE="$TITLE" \
  ./scripts/run-k8s-health.sh "$PROMPT"
fi
log_step_done "Run opencode health sweep" "$step_started"
