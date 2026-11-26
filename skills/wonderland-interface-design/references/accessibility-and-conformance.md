# Accessibility & Interface Conformance

Support keyboard navigation and visible focus, meaningful labels, logical focus order, screen-reader semantics, sufficient contrast, scalable text, reduced-motion preferences, and status communication that does not rely on color alone. Follow applicable platform and WCAG requirements selected by the governing project; state the target version rather than implying universal conformance.

Test keyboard-only flows, focus after dialogs/errors, validation messages, zoom/text scaling, assistive technology where available, and responsive layouts. Automated scans are useful but do not replace manual task-based evaluation. Design tokens should be semantic and versioned, with documented contrast and migration rules.

## Verification checklist
- Primary tasks can be completed without a pointer device.
- Focus order and focus restoration are predictable.
- Errors and statuses are perceivable without color alone.
- Controls expose accessible names, roles, and states.
- Domain authorization is enforced outside the presentation layer.
