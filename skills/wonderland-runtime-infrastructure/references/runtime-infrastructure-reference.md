# Runtime & Infrastructure Reference

## Lifecycle evidence matrix
| Claim | Example evidence |
|---|---|
| Target provisioned | Target identifier, configuration, provisioning result |
| Runtime available | Runtime version, endpoint, readiness result |
| Work executed | Exact command or workload identity, start/end result |
| Exit behavior correct | Exit code and captured output |
| Resource limit effective | Observed measurement under a defined test |
| Network policy effective | Positive and negative connectivity tests |
| State persists | Read-after-restart or read-after-recreation test |
| Isolation effective | Relevant boundary-specific adversarial tests and independent assessment |
| Teardown complete | Runtime-specific teardown result and residual-resource inspection |

## Operational safeguards
- Inspect before mutate.
- Pin versions and image digests where supported.
- Avoid exposing host sockets or privileged endpoints to untrusted workloads.
- Keep credentials out of logs and skill artifacts.
- Use bounded timeouts and cleanup routines.
- Separate guest state, runtime state, and durable Crystal state.
- Preserve evidence even when cleanup fails.

## Failure scenarios to test
Missing socket; unavailable guest; incompatible architecture; failed image retrieval; permission denial; network timeout; resource exhaustion; abrupt termination; corrupted persistent data; partial provisioning; interrupted teardown.

## Status discipline
A runtime command returning zero is evidence only for that command's reported completion. It does not automatically establish isolation, persistence, security, or certification.
