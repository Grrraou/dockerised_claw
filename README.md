# AI Automation Starter (OpenClaw Stack)

A Docker-based stack built around **OpenClaw** with Ollama, Playwright, Chroma, Tesseract OCR, n8n, Grafana, and Prometheus. OpenClaw, n8n, and Grafana expose ports on the host; everything else is internal only.

## Architecture overview

- **OpenClaw** — Main orchestrator (gateway). Connects to Ollama, Chroma, OCR, n8n, and browser automation. **localhost:18789**
- **Ollama** — Local LLM (e.g. `ollama pull llama3.2`). Internal only.
- **Chroma** — Vector DB for memory/embeddings. Internal only.
- **OCR** — Small HTTP service (Tesseract) for image-to-text. Internal only.
- **n8n** — Workflow automation; callable via HTTP from OpenClaw. **localhost:5678**
- **Playwright / Browser** — Browserless Chromium for automation. Internal only.
- **Grafana** — Dashboards. **localhost:3000**
- **Prometheus** — Metrics. Internal only.

All services communicate over the Docker network `internal`. Only OpenClaw, n8n, and Grafana publish host ports.

## First-time setup

1. **Prerequisites:** Docker Engine and Docker Compose v2.

2. **Environment:** Copy the example env and set secrets (never commit `.env`).
   ```bash
   cp env.example .env   # or cp .env.example .env
   # Edit .env: set OPENCLAW_GATEWAY_TOKEN, N8N_ENCRYPTION_KEY, GRAFANA_ADMIN_PASSWORD, etc.
   ```

3. **Build and start:**
   ```bash
   make build
   make start
   ```

4. **Access in the browser:**
   - http://localhost:18789 — OpenClaw gateway/control
   - http://localhost:5678 — n8n
   - http://localhost:3000 — Grafana (login from `.env`)

   **Expose OpenClaw to the local network:** The gateway is already bound to `lan` and the host port is published on `0.0.0.0`, so other devices on the same LAN can use **http://\<host-ip\>:18789** (replace \<host-ip\> with the machine’s IP, e.g. `192.168.1.10`). Add the token in the URL: `http://<host-ip>:18789/#token=YOUR_TOKEN`. If it doesn’t work, allow port 18789 in the host firewall (e.g. `sudo ufw allow 18789/tcp` on Linux, or Windows Firewall).

5. **OpenClaw first-time init (required for the web UI):**
   A default config is in `config/openclaw/openclaw.json`. With the stack running, in a new terminal run:
   ```bash
   docker compose run --rm -it openclaw-cli onboard
   ```
   **If you get “EACCES: permission denied” on `workspace/AGENTS.md`**, the workspace dir must be writable by the container (uid 1000). Run once:
   ```bash
   make openclaw-workspace-perms
   ```
   then run the onboard command again.

   Follow the prompts (model/Ollama, gateway port, optional channels). When the wizard finishes, restart the gateway:
   ```bash
   docker compose restart openclaw
   ```
   Then open http://localhost:18789 and, if asked, paste the gateway token from your `.env`. To get a fresh dashboard URL with token:
   ```bash
   docker compose exec openclaw node dist/index.js dashboard --no-open
   ```

   **If you see “disconnected (1008): pairing required”** in the browser, approve a pending device by editing the gateway’s device files (the CLI can’t run until something is paired, so we approve manually):
   ```bash
   make openclaw-devices-list
   ```
   This lists **Request id**, **clientId**, and **platform** for each pending device (e.g. `openclaw-control-ui` / `Win32` is your browser). Then:
   ```bash
   make openclaw-devices-approve REQUEST_ID=<requestId>
   make openclaw-restart
   ```
   Reload http://localhost:18789; it should connect.  
   Requires `jq` on the host. The script edits `config/openclaw/devices/pending.json` and `paired.json`.

   **If you see “Config invalid” or “invalid end of input”** (e.g. corrupt/empty config), fix it then run onboard again:
   ```bash
   docker compose run --rm openclaw-cli doctor --fix
   docker compose run --rm -it openclaw-cli onboard
   ```
   Or use `make openclaw-fix` (see Makefile).

   If the CLI fails with “Cannot find module” or similar, the image may use a different script. Try:
   ```bash
   docker compose run --rm -it --entrypoint node openclaw-cli openclaw.mjs onboard
   ```

6. **Connect OpenClaw to Ollama:**  
   The stack is already wired: OpenClaw uses `http://ollama:11434` and the default model is set to `ollama/llama3.2` in `config/openclaw/openclaw.json`. Pull a model and restart the gateway:
   ```bash
   docker exec ollama ollama pull llama3.2
   make openclaw-restart
   ```
   To use another model (e.g. `qwen3-coder`), pull it and set `agents.defaults.model.primary` in the config to `ollama/<model>` (or change it in the dashboard under Settings). Recommended: [Ollama + OpenClaw](https://docs.ollama.com/integrations/openclaw).

   **Another Ollama endpoint:** To point OpenClaw at a different Ollama (e.g. another server or host):
   - Set in `.env`: `OLLAMA_BASE_URL=http://host:port/v1` (e.g. `http://192.168.1.100:11434/v1` or `http://host.docker.internal:11434/v1` on Mac/Windows).
   - Restart OpenClaw: `make openclaw-restart`.  
   - Or edit `config/openclaw/openclaw.json`: set `models.providers.ollama.baseUrl` to the desired URL.

   **See also:** [Running OpenClaw in Docker](https://til.simonwillison.net/llms/openclaw-docker) (Simon Willison’s TIL) for onboarding tips, pairing via `exec` into the gateway, and dashboard access.

## Makefile

| Command   | Action                                      |
|----------|---------------------------------------------|
| `make build`   | `docker compose build`                      |
| `make start`   | `docker compose up -d`                     |
| `make stop`    | `docker compose down`                      |
| `make restart` | stop then start                             |
| `make rebuild`  | build with `--no-cache` then `up -d`       |
| `make destroy` | down, remove volumes and orphan containers  |
| `make openclaw-start` | start (or bring up) the OpenClaw gateway container |
| `make openclaw-restart` | restart the OpenClaw gateway |
| `make openclaw-fix` | run OpenClaw config doctor (fix invalid openclaw.json), then run onboard again |
| `make openclaw-workspace-perms` | fix workspace dir permissions (if onboarding fails with EACCES) |
| `make openclaw-devices-list` | list devices/pairing requests (run approve after; see README pairing) |
| `make openclaw-devices-approve REQUEST_ID=uuid` | approve a device (use request id from devices list) |

## Adding a new service

1. Add a new service block in `docker-compose.yml` on the `internal` network.
2. Expose a host port only if you need to access it from your machine: add `ports: - "HOST:CONTAINER"`.
3. If the service needs secrets, add env vars in `docker-compose.yml` (e.g. `MY_SECRET: ${MY_SECRET}`) and document them in `env.example`.

## Security notes

- **Host ports:** Only OpenClaw (18789), n8n (5678), and Grafana (3000) are published. Other services are reachable only from the Docker network.
- **Secrets:** All sensitive values (tokens, passwords, API keys) come from environment variables loaded from `.env`. Keep `.env` out of version control and restrict file permissions.
- **Containers:** No service runs with `privileged: true`. OpenClaw, Grafana, and the OCR service run as non-root where applicable.
- **In production:** Use HTTPS (e.g. a reverse proxy), strong passwords, and app-level or proxy auth for OpenClaw, Grafana, and n8n.

## Folder structure

```
.
├── config/openclaw/
│   └── openclaw.json   # Default config (valid JSON); onboarding writes here
├── workspace/openclaw/ # OpenClaw agent workspace (AGENTS.md, etc.); must be writable by uid 1000
├── docker/
│   ├── openclaw/       # Optional Dockerfile to build OpenClaw from source
│   └── ocr/            # Tesseract OCR HTTP service (Dockerfile + app)
├── prometheus/
│   └── prometheus.yml
├── docker-compose.yml
├── env.example         # Copy to .env
├── Makefile
└── README.md
```

## OpenClaw backend URLs (inside the stack)

OpenClaw is configured to use these hostnames on the `internal` network:

- **Ollama:** `http://ollama:11434`
- **Chroma:** `http://chroma:8000`
- **OCR:** `http://ocr:8080` (POST image, get text)
- **n8n:** `http://n8n:5678`

Configure OpenClaw (or your tools) to use these URLs when running in this Compose stack.
