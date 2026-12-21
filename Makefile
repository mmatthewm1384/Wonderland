SHELL := /bin/zsh
WORKSPACE_ROOT ?= $(CURDIR)
ASSET_DIR ?= $(WORKSPACE_ROOT)/assets
ROOTFS ?= $(ASSET_DIR)/rootfs.img
SENTINEL ?= $(ASSET_DIR)/.rootfs.built
SSH_PUBKEY ?= $(HOME)/.ssh/id_ed25519.pub
LOG_FILE ?= /tmp/vfkit_serial.log
VM_NAME = spark-ephemeral
CPUS = 2
MEMORY = 2048
KERNEL = $(ASSET_DIR)/Image
INITRD = $(ASSET_DIR)/initramfs-virt.img

# Dynamically resolve the active macOS Podman machine socket path for $(PODMAN_MACHINE)
PODMAN_MACHINE ?= wonderland-podman-0-1-0
PODMAN_SOCKET ?= $(shell podman machine inspect $(PODMAN_MACHINE) --format '{{.ConnectionInfo.PodmanSocket.Path}}' 2>/dev/null)
PODMAN_URL ?= unix://$(PODMAN_SOCKET)

.PHONY: all up down clean verify-assets mock-assets check-podman ssh test test-golden test-manifest test-update test-validation test-mesh install-hooks verify-hooks clean-hooks reinstall-hooks lint typecheck ci py-venv py-install control-daemon-run

all: up

check-podman:
	@if ! podman machine inspect $(PODMAN_MACHINE) >/dev/null 2>&1; then \
		echo "[+] Podman machine '$(PODMAN_MACHINE)' not found. Initializing..."; \
		podman machine init --cpus 4 --memory 4096 --disk-size 40 $(PODMAN_MACHINE); \
	fi
	@if ! podman machine inspect $(PODMAN_MACHINE) --format '{{.State}}' 2>/dev/null | grep -q "running"; then \
		echo "[+] Starting Podman machine $(PODMAN_MACHINE)..."; \
		podman machine start $(PODMAN_MACHINE); \
	else \
		echo "[+] Podman machine $(PODMAN_MACHINE) is already running."; \
	fi

verify-assets:
	@echo "[+] Verifying Spark assets..."
	@if [ ! -s "$(KERNEL)" ]; then echo "[!] Error: Kernel '$(KERNEL)' missing or empty."; exit 1; fi
	@if [ ! -s "$(INITRD)" ]; then echo "[!] Error: Initrd '$(INITRD)' missing or empty."; exit 1; fi
	@if [ ! -s "$(ROOTFS)" ]; then echo "[!] Error: RootFS '$(ROOTFS)' missing or empty. Run make clean && make up first."; exit 1; fi
	@echo "  [OK] Kernel present"
	@echo "  [OK] Initrd present"
	@echo "  [OK] RootFS present"

up: $(ROOTFS) verify-assets check-podman
	@echo "[+] Launching Spark micro-VM ($(VM_NAME))..."
	@rm -f "$(LOG_FILE)"
	vfkit \
		--cpus $(CPUS) \
		--memory $(MEMORY) \
		--kernel "$(KERNEL)" \
		--initrd "$(INITRD)" \
		--kernel-cmdline "console=ttyS0 console=hvc0 root=/dev/vda rw systemd.unit=multi-user.target panic=1" \
		--device virtio-blk,path="$(ROOTFS)" \
		--device virtio-net,nat \
		--device virtio-fs,sharedDir="$(ASSET_DIR)",mountTag="workspace-share" \
		--device virtio-serial,logFilePath="$(LOG_FILE)"

ssh:
	@echo "[+] Resolving Spark micro-VM IP address from macOS DHCP leases..."
	@VM_IP=$$(plutil -p /var/db/dhcpd_leases 2>/dev/null | grep -B 2 -A 10 "vfkit" | grep "ip_address" | awk -F'"' '{print $$4}' | tail -n 1); \
	if [ -z "$$VM_IP" ]; then \
		echo "[!] DHCP lease not found. Inspecting recent serial log entries..."; \
		tail -n 30 $(LOG_FILE); \
		exit 1; \
	fi; \
	echo "[+] Connecting to root@$$VM_IP via SSH..."; \
	ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i $(shell dirname $(SSH_PUBKEY))/id_ed25519 root@$$VM_IP

$(ROOTFS): $(SENTINEL)

$(SENTINEL): check-podman
	@RESOLVED_SOCKET=$$(podman machine inspect $(PODMAN_MACHINE) --format '{{.ConnectionInfo.PodmanSocket.Path}}' 2>/dev/null); \
	if [ -z "$$RESOLVED_SOCKET" ]; then \
		RESOLVED_SOCKET="$(PODMAN_SOCKET)"; \
	fi; \
	if [ -z "$$RESOLVED_SOCKET" ]; then \
		echo "[!] Error: Unable to resolve Podman socket path for $(PODMAN_MACHINE)."; \
		exit 1; \
	fi; \
	RESOLVED_URL="unix://$$RESOLVED_SOCKET"; \
	echo "[+] Verifying Podman socket at $$RESOLVED_URL..."; \
	for i in {1..15}; do \
		podman --url "$$RESOLVED_URL" info >/dev/null 2>&1 && break; \
		sleep 1; \
	done; \
	CURRENT_IMAGE_ID=$$(podman --url "$$RESOLVED_URL" inspect --format='{{.Id}}' localhost/spark-rootfs:local 2>/dev/null || echo "none"); \
	RECORDED_IMAGE_ID=$$(cat $@ 2>/dev/null || echo "none"); \
	if [ "$$CURRENT_IMAGE_ID" = "$$RECORDED_IMAGE_ID" ] && [ -f "$(ROOTFS)" ]; then \
		echo "[+] RootFS and container image are up to date. Skipping rebuild."; \
	else \
		echo "[+] Rebuilding rootfs.img..."; \
		rm -f $(ROOTFS); \
		dd if=/dev/zero of=$(ROOTFS) bs=1M count=2048 status=progress; \
		echo "[+] Exporting container rootfs to staging..."; \
		podman --url "$$RESOLVED_URL" rm -f temp-spark-ctr >/dev/null 2>&1 || true; \
		podman --url "$$RESOLVED_URL" create --name temp-spark-ctr localhost/spark-rootfs:local; \
		rm -rf /tmp/spark-rootfs-staging; \
		mkdir -p /tmp/spark-rootfs-staging; \
		podman --url "$$RESOLVED_URL" export temp-spark-ctr | tar -x -C /tmp/spark-rootfs-staging; \
		podman --url "$$RESOLVED_URL" rm temp-spark-ctr; \
		mkdir -p /tmp/spark-rootfs-staging/root/.ssh; \
		chmod 700 /tmp/spark-rootfs-staging/root/.ssh; \
		if [ -f "$(SSH_PUBKEY)" ]; then \
			cp "$(SSH_PUBKEY)" /tmp/spark-rootfs-staging/root/.ssh/authorized_keys; \
			chmod 600 /tmp/spark-rootfs-staging/root/.ssh/authorized_keys; \
		elif [ -n "$(SSH_PUBKEY)" ]; then \
			printf '%s\n' "$(SSH_PUBKEY)" > /tmp/spark-rootfs-staging/root/.ssh/authorized_keys; \
			chmod 600 /tmp/spark-rootfs-staging/root/.ssh/authorized_keys; \
		fi; \
		mkfs.ext4 -L "SPARKROOT" -d /tmp/spark-rootfs-staging $(ROOTFS); \
		rm -rf /tmp/spark-rootfs-staging; \
		echo "$$CURRENT_IMAGE_ID" > $@; \
		echo "[PASS] RootFS built and sentinel updated successfully."; \
	fi

lint:
	@echo "[\033[38;2;176;0;64mREROUTE\033[0m] Running Ruff static analysis..."
	ruff check .

# --- Python Package & Entity Pipeline Testing Targets ---

py-venv: ## Ensure python virtual environment exists for packaging & testing
	@if [ ! -d "venv" ]; then \
		echo "[+] Creating Python virtual environment..."; \
		python3 -m venv venv; \
		venv/bin/pip install --upgrade pip setuptools wheel; \
	fi

py-install: py-venv ## Install package in editable mode with dev dependencies
	@echo "==> Installing Wonderland package & spaCy dependencies..."
	venv/bin/pip install -e ".[dev]"
	venv/bin/python -m spacy download en_core_web_sm

typecheck: py-venv ## Run MyPy static type checking
	@echo "==> Running MyPy type checker..."
	venv/bin/mypy --config-file pyproject.toml --explicit-package-bases wonderland scripts

test:
	@echo "[+] Running Wonderland regression validation suite..."
	@$(MAKE) mock-assets
	@$(MAKE) test-golden
	@$(MAKE) test-manifest
	@echo "[+] Running spaCy entity & dependency pipeline tests..."
	@$(MAKE) py-venv
	venv/bin/pytest -v
	@echo "[PASS] All validation and pipeline test suites executed successfully."
	@echo "[TEST] Running Wonderland platform test suite..."
	@cd $(WORKSPACE_ROOT) && ./.venv/bin/pytest tests/ -v

test-validation: py-venv ## Run system environment validation tests
	@echo "[\033[38;2;176;0;64mVALIDATION\033[0m] Running host environment validation tests..."
	venv/bin/pytest tests/test_validation.py -v
	@echo "[PASS] Validation test suite executed successfully."

test-mesh: py-venv ## Run mesh ACL policy and network security unit tests
	@echo "[\033[38;2;176;0;64mMESH\033[0m] Running Tailscale ACL and mesh security unit tests..."
	venv/bin/pytest tests/test_mesh_acls.py -v
	@echo "[PASS] Mesh test suite executed successfully."

ci: lint typecheck test test-validation test-mesh verify-hooks
	@echo "[\033[38;2;176;0;64mREROUTE\033[0m] CI pipeline completed successfully."

test-golden:
	@echo "[+] Running golden file regression tests..."
	python3 $(WORKSPACE_ROOT)/tests/test_golden.py

test-manifest:
	@echo "[+] Running rootfs manifest golden test..."
	python3 $(WORKSPACE_ROOT)/tests/test_manifest.py

test-update:
	@echo "[+] Updating all golden reference files..."
	python3 $(WORKSPACE_ROOT)/tests/test_golden.py --update
	python3 $(WORKSPACE_ROOT)/tests/test_manifest.py --update
	@echo "[PASS] All golden references successfully updated."

mock-assets:
	@echo "[+] Generating mock kernel and initrd stubs for CI..."
	@mkdir -p $(ASSET_DIR)
	@touch $(KERNEL)
	@touch $(INITRD)
	@echo "[+] Generating mock serial boot log..."
	@echo "[    0.000000] Linux version 6.x.x-mock (wonderland) #1 SMP PREEMPT" > $(LOG_FILE)
	@echo "[    0.500000] systemd[1]: Reached target Multi-User System." >> $(LOG_FILE)
	@echo "[    1.000000] Spark ephemeral guest initialized successfully." >> $(LOG_FILE)

install-hooks:
	@echo "[+] Installing Git pre-commit and pre-push hooks..."
	@mkdir -p .git/hooks
	@printf '#!/usr/bin/env zsh\n' > .git/hooks/pre-commit
	@printf 'STAGED_FILES=$$(git diff --cached --name-only --diff-filter=ACM | grep "\.py$$")\n' >> .git/hooks/pre-commit
	@printf 'if [ -n "$$STAGED_FILES" ]; then\n' >> .git/hooks/pre-commit
	@printf '    echo "[\033[38;2;176;0;64mPRE-COMMIT\033[0m] Formatting staged Python files..."\n' >> .git/hooks/pre-commit
	@printf '    echo "$$STAGED_FILES" | xargs ruff format\n' >> .git/hooks/pre-commit
	@printf '    echo "[\033[38;2;176;0;64mPRE-COMMIT\033[0m] Running Ruff linter checks on staged files..."\n' >> .git/hooks/pre-commit
	@printf '    echo "$$STAGED_FILES" | xargs ruff check --fix\n' >> .git/hooks/pre-commit
	@printf '    if [ $$? -ne 0 ]; then\n' >> .git/hooks/pre-commit
	@printf '        echo "[!] LINTER FAILURE: Commit aborted. Fix errors before committing."\n' >> .git/hooks/pre-commit
	@printf '        exit 1\n' >> .git/hooks/pre-commit
	@printf '    fi\n' >> .git/hooks/pre-commit
	@printf '    echo "$$STAGED_FILES" | xargs git add\n' >> .git/hooks/pre-commit
	@printf 'fi\n' >> .git/hooks/pre-commit
	@printf 'exit 0\n' >> .git/hooks/pre-commit
	@chmod +x .git/hooks/pre-commit
	@printf '#!/usr/bin/env zsh\n' > .git/hooks/pre-push
	@printf 'echo "[\033[38;2;176;0;64mPRE-PUSH\033[0m] Running local pre-push CI validation..."\n' >> .git/hooks/pre-push
	@printf 'make ci\n' >> .git/hooks/pre-push
	@printf 'if [ $$? -ne 0 ]; then\n' >> .git/hooks/pre-push
	@printf '    echo ""\n' >> .git/hooks/pre-push
	@printf '    echo "[!] CI VALIDATION FAILURE: Push aborted."\n' >> .git/hooks/pre-push
	@printf '    echo "[!] Fix linter errors or failing tests before pushing."\n' >> .git/hooks/pre-push
	@printf '    exit 1\n' >> .git/hooks/pre-push
	@printf 'fi\n' >> .git/hooks/pre-push
	@printf 'echo "[PASS] Pre-push CI validation passed successfully."\n' >> .git/hooks/pre-push
	@printf 'exit 0\n' >> .git/hooks/pre-push
	@chmod +x .git/hooks/pre-push
	@echo "[PASS] Git pre-commit and pre-push hooks installed successfully."

verify-hooks:
	@echo "[+] Verifying Git hooks status..."
	@if [ ! -f ".git/hooks/pre-commit" ]; then \
		echo "[!] Error: .git/hooks/pre-commit is missing. Run 'make install-hooks'."; \
		exit 1; \
	fi
	@if [ ! -x ".git/hooks/pre-commit" ]; then \
		echo "[!] Error: .git/hooks/pre-commit is not executable."; \
		exit 1; \
	fi
	@if [ ! -f ".git/hooks/pre-push" ]; then \
		echo "[!] Error: .git/hooks/pre-push is missing. Run 'make install-hooks'."; \
		exit 1; \
	fi
	@if [ ! -x ".git/hooks/pre-push" ]; then \
		echo "[!] Error: .git/hooks/pre-push is not executable."; \
		exit 1; \
	fi
	@echo "[PASS] All git hooks are installed, configured, and executable."

clean-hooks:
	@echo "[+] Removing git hooks from .git/hooks..."
	@rm -f .git/hooks/pre-commit .git/hooks/pre-push
	@echo "[PASS] Git hooks purged successfully."

reinstall-hooks: clean-hooks install-hooks verify-hooks
	@echo "[PASS] Git hooks successfully reinstalled and verified."

down:
	@echo "[+] Terminating running vfkit instances..."
	@pkill -f vfkit || true

clean: down
	@echo "[+] Purging ephemeral state, Python caches, build artifacts, and forensic footprints..."
	@rm -f $(ROOTFS) $(SENTINEL) $(LOG_FILE)
	@rm -rf venv/ build/ dist/ *.egg-info .pytest_cache .mypy_cache .cov* htmlcov/
	@find . -type f -name "*.pyc" -delete
	@find . -type d -name "__pycache__" -delete
	@echo "[+] Teardown complete. Volatile RAM, Python caches, and disk traces scrubbed."

control-daemon-run: py-venv
	@echo "Starting Wonderland Control Daemon..."
	PYTHONPATH=. python3 -m wonderland.control

# --- AURA Visual Docs & Governance (on-demand) ---
DOCS_ROOT    := /Users/Wonderland/Wonderland/docs
DOCS_OUT     := /Users/Wonderland/Wonderland/docs/visual/out
EVIDENCE_DIR ?= $(WORKSPACE_ROOT)/evidence
INV_SCRIPT   ?= $(WORKSPACE_ROOT)/scripts/check_docs_inventory.py
DRIFT_SCRIPT ?= $(WORKSPACE_ROOT)/scripts/check_style_drift.py

.PHONY: docs-render docs-apply docs-verify docs-sync docs-tamper-check docs-evidence-record docs-evidence-and-tamper

docs-render:
	python3 /Users/Wonderland/Wonderland/scripts/render_aura_docs.py --docs-root $(DOCS_ROOT) --out-dir $(DOCS_OUT) --dry-run

docs-apply:
	python3 /Users/Wonderland/Wonderland/scripts/render_aura_docs.py --docs-root $(DOCS_ROOT) --out-dir $(DOCS_OUT) --apply

docs-verify:
	python3 /Users/Wonderland/Wonderland/scripts/check_style_drift.py $(DOCS_ROOT)
	python3 /Users/Wonderland/Wonderland/scripts/check_docs_inventory.py --docs-root $(DOCS_ROOT) --workspace-root /Users/Wonderland/Wonderland

docs-sync: docs-apply docs-verify

docs-tamper-check:
	@set -u; \
	TMP_BASE="/tmp/wonderland_tamper_$$$$"; \
	TMP_INV_DOCS="$${TMP_BASE}/inv_docs"; \
	TMP_EXPECTED="$${TMP_BASE}/expected_docs.txt"; \
	TMP_WS="$${TMP_BASE}/ws"; \
	TMP_DRIFT_DOCS="$${TMP_WS}/docs"; \
	TMP_SRC="$${TMP_WS}/src/sample_artifact.txt"; \
	TMP_DRIFT_DOC="$${TMP_DRIFT_DOCS}/sample.md"; \
	TMP_OUT="$${TMP_BASE}/out.txt"; \
	cleanup() { rm -rf -- "$${TMP_BASE}"; }; \
	trap cleanup EXIT; \
	mkdir -p -- "$${TMP_INV_DOCS}" "$${TMP_DRIFT_DOCS}" "$$(dirname -- "$${TMP_SRC}")"; \
	cp -R "$(DOCS_ROOT)/." "$${TMP_INV_DOCS}/"; \
	printf '%s\n' "$${TMP_INV_DOCS}/missing-spec.md" > "$${TMP_EXPECTED}"; \
	printf '\nSee [missing target](./does-not-exist.md).\n' >> "$${TMP_INV_DOCS}/INDEX.md"; \
	set +e; \
	python3 "$(INV_SCRIPT)" --docs-root "$${TMP_INV_DOCS}" --expected-list "$${TMP_EXPECTED}" --json > "$${TMP_OUT}" 2>&1; \
	inv_tamper_rc=$$?; \
	printf 'baseline payload v1\n' > "$${TMP_SRC}"; \
	real_hash="$$(shasum -a 256 "$${TMP_SRC}" | awk '{print $$1}')"; \
	printf '%s\n' "- title: Sample Digest Check Doc" "- source: src/sample_artifact.txt" "- source_sha256: $${real_hash}" "- style: spark.runbook.lut.wstyle.toml" "- status: PROPOSED" "" "Observed digest check [KNOWN]." > "$${TMP_DRIFT_DOC}"; \
	python3 "$(DRIFT_SCRIPT)" "$${TMP_DRIFT_DOCS}" "$${TMP_WS}" >/dev/null; \
	printf 'tampered payload v2\n' > "$${TMP_SRC}"; \
	python3 "$(DRIFT_SCRIPT)" "$${TMP_DRIFT_DOCS}" "$${TMP_WS}" > "$${TMP_OUT}" 2>&1; \
	drift_tamper_rc=$$?; \
	set -e; \
	printf 'tamper_exit_codes: check_docs_inventory.py=%d check_style_drift.py=%d\n' "$$inv_tamper_rc" "$$drift_tamper_rc"; \
	if [ "$$inv_tamper_rc" -eq 0 ] || [ "$$drift_tamper_rc" -eq 0 ]; then \
		exit 1; \
	fi

docs-evidence-record:
	@set -u; \
	ts_utc="$$(date -u '+%Y%m%dT%H%M%SZ')"; \
	ts_iso="$$(date -u '+%Y-%m-%dT%H:%M:%SZ')"; \
	mkdir -p -- "$(EVIDENCE_DIR)"; \
	raw_log="$${EVIDENCE_DIR}/.tmp_docs_verify_$${ts_utc}_$$$$.log"; \
	out_file="$${EVIDENCE_DIR}/EVD-DOCS-VERIFY-$${ts_utc}.md"; \
	cleanup() { rm -f -- "$${raw_log}"; }; \
	trap cleanup EXIT; \
	{ \
		set +e; \
		python3 "$(INV_SCRIPT)" --docs-root "$(DOCS_ROOT)" --workspace-root "$(WORKSPACE_ROOT)" --json; \
		inv_rc=$$?; \
		python3 "$(DRIFT_SCRIPT)" "$(DOCS_ROOT)" "$(WORKSPACE_ROOT)"; \
		drift_rc=$$?; \
		set -e; \
		printf '\ncheck_docs_inventory.py=%d check_style_drift.py=%d\n' "$$inv_rc" "$$drift_rc"; \
	} > "$${raw_log}" 2>&1; \
	inv_rc="$$(awk -F'[= ]' '/^check_docs_inventory\.py=/{print $$2}' "$${raw_log}")"; \
	drift_rc="$$(awk -F'[= ]' '/^check_style_drift\.py=/{print $$4}' "$${raw_log}")"; \
	if [ -z "$${inv_rc}" ] || [ -z "$${drift_rc}" ] || [ "$${inv_rc}" -eq 2 ] || [ "$${drift_rc}" -eq 2 ]; then \
		evd_status="INCONCLUSIVE"; overall_rc=1; \
	elif [ "$${inv_rc}" -eq 0 ] && [ "$${drift_rc}" -eq 0 ]; then \
		evd_status="PASS"; overall_rc=0; \
	else \
		evd_status="FAIL"; overall_rc=1; \
	fi; \
	raw_sha256="$$(shasum -a 256 "$${raw_log}" | awk '{print $$1}')"; \
	{ \
		printf -- '---\nevidence_id: EVD-DOCS-VERIFY-%s\nstatus: %s\nrecorded_at: "%s"\nraw_log_sha256: "%s"\n---\n\n' "$${ts_utc}" "$${evd_status}" "$${ts_iso}" "$${raw_sha256}"; \
		cat "$${raw_log}"; \
	} > "$${out_file}"; \
	printf 'wrote_evidence: %s status=%s\n' "$${out_file}" "$${evd_status}"; \
	exit "$${overall_rc}"

docs-evidence-and-tamper:
	@set -u; \
	set +e; \
	$(MAKE) -C "$(WORKSPACE_ROOT)" docs-evidence-record; \
	evd_rc=$$?; \
	$(MAKE) -C "$(WORKSPACE_ROOT)" docs-tamper-check; \
	tamper_rc=$$?; \
	set -e; \
	printf 'outcomes: docs-evidence-record(rc=%d) docs-tamper-check(rc=%d)\n' "$$evd_rc" "$$tamper_rc"; \
	if [ "$$evd_rc" -ne 0 ] || [ "$$tamper_rc" -ne 0 ]; then \
		exit 1; \
	fi
