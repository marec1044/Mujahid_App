from __future__ import annotations

import importlib.util
from pathlib import Path


PROJECT_ROOT = Path(__file__).resolve().parents[2]
VALIDATOR_PATH = (
    PROJECT_ROOT
    / "reports"
    / "rag_integration_audit"
    / "retrieval_benchmark"
    / "gold_set_repair"
    / "build_repair_artifacts.py"
)

spec = importlib.util.spec_from_file_location("gold_set_validator", VALIDATOR_PATH)
assert spec and spec.loader
gold_validator = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gold_validator)


def test_repaired_gold_set_is_structurally_valid() -> None:
    assert gold_validator.validate_gold_set() == {
        "user_facing": 17,
        "retrieval_diagnostics": 6,
        "clarification_abstention": 12,
        "total": 35,
        "unique_passages": 25,
    }
