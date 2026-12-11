# Golden Baseline (pin-golden-runtime)

- **KNOWN:** Guest micro-VM baselines standardize on `linux/arm64` Debian (`trixie-slim` and `bookworm-slim`) rather than Ubuntu or Alpine, including `wonderland/golden-debian:0.1.2` (`Debian 13.8` Trixie with `micro 2.0.14`) and `golden-debian-trixie-0.1.0.img`.
- **KNOWN:** `tests/test_golden.py` and `tests/test_manifest.py` were updated on `feat/wonderland-consolidation-20261211` (`ff76710f7`) for clean local `pytest` runs when Spark assets are absent.
- **UNKNOWN:** Current CI check status on PR #18 (`feat/wonderland-consolidation-20261211`) in this turn.
