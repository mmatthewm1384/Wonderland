# Verification & Testing Reference

## Requirement traceability
`requirement_id → claim → preconditions → test_id → expected result → observed result → evidence → status`

## Test record minimum
Test identifier; target and version; environment; preconditions; procedure; expected result; observed result; start/end or execution reference where available; exit status; evidence location; status; limitations.

## Test families
- **Unit:** isolated behavior under controlled inputs.
- **Integration:** interaction across component boundaries.
- **Conformance:** adherence to a contract or schema.
- **Regression:** preservation of previously accepted behavior.
- **Negative:** rejection of invalid, unauthorized, malformed, or unavailable conditions.
- **Adversarial:** attempts to violate security or integrity assumptions.
- **Recovery:** restoration after loss, interruption, corruption, or rollback.
- **Performance/resource:** measured behavior under defined load and limits.

## Interpretation safeguards
- A skipped test is not a pass.
- A flaky test is not reliably passing until investigated under the defined policy.
- Mocked behavior does not prove real integration behavior.
- A green test suite only supports the claims actually covered.
- A successful process exit does not prove every expected side effect occurred.
- Independent verification and formal certification are separate decisions.
