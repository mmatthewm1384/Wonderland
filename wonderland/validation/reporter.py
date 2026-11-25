import json
import time

from wonderland.validation.suite import ValidationSuite


class ValidationReporter:
    def __init__(self, suite: ValidationSuite) -> None:
        self.suite = suite

    def generate_report(self) -> str:
        """Generate a structured JSON audit report of all environment checks."""
        report = {
            "timestamp": time.time(),
            "workspace": str(self.suite.workspace_root),
            "allPassed": all(r.passed for r in self.suite.results),
            "checks": [
                {"name": r.name, "passed": r.passed, "message": r.message}
                for r in self.suite.results
            ],
        }
        return json.dumps(report, indent=2)
