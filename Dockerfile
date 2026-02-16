# syntax=docker/dockerfile:1
FROM node:20-alpine AS runtime

RUN apk add --no-cache bash ca-certificates curl jq

ARG KUBECTL_VERSION=v1.29.2
RUN curl -fsSL -o /usr/local/bin/kubectl \
    "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/amd64/kubectl" \
 && chmod +x /usr/local/bin/kubectl

# Install OpenCode CLI
RUN npm install -g opencode-ai

WORKDIR /app

COPY .opencode/ ./.opencode/
COPY scripts/ ./scripts/
COPY opencode.json ./opencode.json

RUN chmod +x ./scripts/run-k8s-health.sh

CMD ["opencode", "--help"]
