SHELL := /bin/sh
.DEFAULT_GOAL := init

ENV_FILE ?= .env
MODE ?= reality
DEST ?= www.cloudflare.com
SERVER_HOST ?=
FORCE ?=

XRAY_IMAGE ?= $(shell sed -n 's/^FROM[[:space:]]*//p' docker/xray/Dockerfile | head -n1)

.PHONY: init help

help:
	@printf '%s\n' \
		'Usage: make init [VARIABLE=value]' \
		'' \
		'Generate .env with UUID, REALITY keys and SID.' \
		'' \
		'Variables:' \
		'  MODE=reality|grpc   Config template to use (default: reality)' \
		'  SERVER_HOST=host    Public IP/domain for VLESS link (default: auto-detect)' \
		'  DEST=host           REALITY destination site (default: www.cloudflare.com)' \
		'  ENV_FILE=path       Output env file (default: .env)' \
		'  FORCE=1             Back up and overwrite existing .env'

init:
	@set -eu; \
	if ! command -v docker >/dev/null 2>&1; then \
		echo "error: docker not found; install Docker first" >&2; \
		exit 1; \
	fi; \
	MODE='$(MODE)'; \
	DEST='$(DEST)'; \
	SERVER_HOST='$(SERVER_HOST)'; \
	FORCE='$(FORCE)'; \
	ENV_FILE='$(ENV_FILE)'; \
	XRAY_IMAGE='$(XRAY_IMAGE)'; \
	tpl="docker/xray/conf/config.$$MODE.json.tpl"; \
	if [ ! -f "$$tpl" ]; then \
		echo "error: template not found: $$tpl" >&2; \
		echo "available templates:" >&2; \
		ls -1 docker/xray/conf/config.*.json.tpl >&2 2>/dev/null || true; \
		exit 1; \
	fi; \
	if [ -e "$$ENV_FILE" ]; then \
		if [ "$$FORCE" != "1" ]; then \
			echo "error: $$ENV_FILE already exists; not overwriting." >&2; \
			echo "hint: run 'make init FORCE=1' to back up and regenerate." >&2; \
			exit 1; \
		fi; \
		backup="$$ENV_FILE.bak.$$(date -u +%Y%m%dT%H%M%SZ)"; \
		cp -p "$$ENV_FILE" "$$backup"; \
		echo "backup saved: $$backup"; \
	fi; \
	if command -v uuidgen >/dev/null 2>&1; then \
		UUID="$$(uuidgen | tr 'A-Z' 'a-z')"; \
	else \
		UUID="$$(cat /proc/sys/kernel/random/uuid)"; \
	fi; \
	if command -v openssl >/dev/null 2>&1; then \
		SID="$$(openssl rand -hex 8)"; \
	else \
		SID="$$(od -An -N8 -tx1 /dev/urandom | tr -d ' \n')"; \
	fi; \
	keys="$$(docker run --rm --entrypoint xray "$$XRAY_IMAGE" x25519)"; \
	PRIVATE_KEY="$$(printf '%s\n' "$$keys" | sed -n -e 's/^Private key:[[:space:]]*//p' -e 's/^PrivateKey:[[:space:]]*//p' | head -n1 | tr -d '\r ')"; \
	if [ -z "$$PRIVATE_KEY" ]; then \
		echo "error: failed to parse private key from 'xray x25519' output" >&2; \
		exit 1; \
	fi; \
	if [ -z "$$SERVER_HOST" ]; then \
		if command -v curl >/dev/null 2>&1; then \
			SERVER_HOST="$$(curl -4 -fsS --max-time 5 https://api.ipify.org 2>/dev/null || curl -4 -fsS --max-time 5 https://ifconfig.me/ip 2>/dev/null || true)"; \
		fi; \
		if [ -z "$$SERVER_HOST" ]; then \
			echo "warning: SERVER_HOST not detected; set it in $$ENV_FILE before starting" >&2; \
		fi; \
	fi; \
	tmp="$$ENV_FILE.tmp.$$$$"; \
	trap 'rm -f "$$tmp"' 0; \
	MODE="$$MODE" SERVER_HOST="$$SERVER_HOST" UUID="$$UUID" DEST="$$DEST" PRIVATE_KEY="$$PRIVATE_KEY" SID="$$SID" \
		awk 'BEGIN { split("MODE SERVER_HOST UUID DEST PRIVATE_KEY SID", keys) } { replaced=0; for (i=1; i<=6; i++) { k=keys[i]; if (index($$0, k "=") == 1) { print k "=" ENVIRON[k]; replaced=1; break } } if (!replaced) print }' .env.example > "$$tmp"; \
	chmod 600 "$$tmp"; \
	mv "$$tmp" "$$ENV_FILE"; \
	trap - 0; \
	echo "Generated $$ENV_FILE:"; \
	echo "  MODE=$$MODE"; \
	echo "  SERVER_HOST=$$SERVER_HOST"; \
	echo "  UUID=$$UUID"; \
	echo "  SID=$$SID"; \
	echo "Next steps:"; \
	echo "  docker compose up -d --force-recreate"; \
	echo "  VLESS link: ./logs/vless-link.txt (or: docker compose logs xray)"
