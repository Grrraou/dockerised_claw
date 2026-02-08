# Optional: build OpenClaw from source when you need a custom version.
# Default stack uses the pre-built image OPENCLAW_IMAGE (see .env.example).
# Use this by setting in docker-compose: build: context: ./docker/openclaw

FROM node:22-bookworm

ARG OPENCLAW_REPO=https://github.com/openclaw/openclaw.git
ARG OPENCLAW_REF=main

RUN apt-get update && apt-get install -y --no-install-recommends git ca-certificates \
    && rm -rf /var/lib/apt/lists/*

RUN corepack enable && corepack prepare pnpm@latest --activate

WORKDIR /app
RUN git clone --depth 1 --branch "$OPENCLAW_REF" "$OPENCLAW_REPO" . || git clone --depth 1 "$OPENCLAW_REPO" .
RUN pnpm install --frozen-lockfile || pnpm install
RUN pnpm build
RUN pnpm ui:build 2>/dev/null || true

ENV NODE_ENV=production
RUN chown -R node:node /app
USER node

EXPOSE 18789
CMD ["node", "dist/index.js", "gateway", "--bind", "0.0.0.0", "--port", "18789"]
