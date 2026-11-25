# ==============================================================================
# WONDERLAND PLATFORM — wonderland-slim Build & Test Automation
# Located at: wonderland/forge/images/wonderland-slim/Makefile
# ==============================================================================

SHELL := /bin/zsh
.SHELLFLAGS := -euo pipefail -c

IMAGE_NAME ?= wonderland-slim
TAG ?= trixie
REGISTRY ?= local.wonderland.mesh
FULL_IMAGE := $(REGISTRY)/$(IMAGE_NAME):$(TAG)

WORKSPACE_ROOT := ../../../..

# Dynamically detect active container engine (docker vs nerdctl/containerd)
ENGINE ?= $(shell if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then echo docker; elif command -v nerdctl >/dev/null 2>&1; then echo nerdctl; else echo docker; fi)

.PHONY: all build verify test export clean

all: build verify test export

build:
	@echo "[FORGE] Building $(FULL_IMAGE) using $(ENGINE)..."
	@$(ENGINE) build -t $(FULL_IMAGE) .

verify:
	@echo "[VERIFY] Running security and capability assertions on $(FULL_IMAGE)..."
	@$(ENGINE) run --rm --user wonderland $(FULL_IMAGE) whoami | grep -q 'wonderland' && echo "[PASS] Non-root user verified."
	@$(ENGINE) run --rm --user wonderland $(FULL_IMAGE) python3 --version | grep -q 'Python' && echo "[PASS] Python toolchain verified."
	@$(ENGINE) run --rm --user wonderland $(FULL_IMAGE) env | grep -q 'AURA' && echo "[PASS] AURA environment configured."

test:
    @echo "[TEST] Running Wonderland platform test suite..."
	@cd $(WORKSPACE_ROOT) && ./.venv/bin/pytest tests/ -v

export:
	@echo "[FORGE] Exporting rootfs archive for Spark provisioning using $(ENGINE)..."
	@mkdir -p $(WORKSPACE_ROOT)/artifacts/images
	@container_id=$$($(ENGINE) create $(FULL_IMAGE)); \
	$(ENGINE) export $$container_id | gzip > $(WORKSPACE_ROOT)/artifacts/images/wonderland-slim-$(TAG).tar.gz; \
	$(ENGINE) rm $$container_id; \
	echo "[PASS] Artifact exported to $(WORKSPACE_ROOT)/artifacts/images/wonderland-slim-$(TAG).tar.gz"

clean:
	@echo "[CLEAN] Removing local image artifacts..."
	@$(ENGINE) rmi -f $(FULL_IMAGE) 2>/dev/null || true
