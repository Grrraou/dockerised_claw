# AI Automation Starter — container lifecycle
# Requires: Docker, Docker Compose v2

COMPOSE = docker compose
COMPOSE_FILE = docker-compose.yml

.PHONY: build start stop restart rebuild destroy openclaw-start openclaw-restart openclaw-fix openclaw-workspace-perms openclaw-devices-list openclaw-devices-approve

build:
	$(COMPOSE) -f $(COMPOSE_FILE) build

start:
	$(COMPOSE) -f $(COMPOSE_FILE) up -d
	$(COMPOSE) -f $(COMPOSE_FILE) up -d openclaw

stop:
	$(COMPOSE) -f $(COMPOSE_FILE) down

restart: stop start

rebuild:
	$(COMPOSE) -f $(COMPOSE_FILE) build --no-cache
	$(COMPOSE) -f $(COMPOSE_FILE) up -d

destroy:
	$(COMPOSE) -f $(COMPOSE_FILE) down -v --remove-orphans

# Start (or ensure) OpenClaw gateway. Use after 'make start' if the gateway didn't come up.
openclaw-start:
	$(COMPOSE) -f $(COMPOSE_FILE) up -d openclaw

openclaw-restart:
	$(COMPOSE) -f $(COMPOSE_FILE) restart openclaw

openclaw-fix:
	$(COMPOSE) -f $(COMPOSE_FILE) run --rm openclaw-cli doctor --fix
	@echo "Now run: docker compose run --rm -it openclaw-cli onboard"

# Fix workspace permissions (EACCES on AGENTS.md). Run once if onboarding fails with permission denied.
openclaw-workspace-perms:
	docker run --rm -v "$(CURDIR)/workspace/openclaw:/workspace" alpine chown -R 1000:1000 /workspace
	@echo "Workspace is now writable by OpenClaw (uid 1000). Re-run: docker compose run --rm -it openclaw-cli onboard"

# List pending devices (when CLI fails with "pairing required"). Edit config/openclaw/devices/pending.json or use openclaw-approve-by-file.
openclaw-devices-list:
	@chmod +x "$(CURDIR)/scripts/openclaw-approve-device.sh" 2>/dev/null; "$(CURDIR)/scripts/openclaw-approve-device.sh"


# Approve a device (edits devices/pending.json + paired.json). Example: make openclaw-devices-approve REQUEST_ID=44a5f9bc-e75f-420a-8948-129553d41c00
openclaw-devices-approve:
	@test -n "$(REQUEST_ID)" || (echo "Usage: make openclaw-devices-approve REQUEST_ID=<request-uuid>"; $(MAKE) openclaw-devices-list; exit 1)
	@chmod +x "$(CURDIR)/scripts/openclaw-approve-device.sh" 2>/dev/null; "$(CURDIR)/scripts/openclaw-approve-device.sh" $(REQUEST_ID)
