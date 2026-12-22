"""Test-only synthetic records for Gold Case schema and semantic validation."""
from __future__ import annotations

import copy
import importlib.util
from pathlib import Path

import pytest

from app.knowledge.evaluation.gold_case_validation import (
    validate_bundle,
    validate_case_semantics,
    validate_schema,
)


ROOT = Path(__file__).resolve().parents[2]
SCHEMA = ROOT / "reports/rag_integration_audit/retrieval_benchmark/gold_case.schema.json"
HAS_JSONSCHEMA = importlib.util.find_spec("jsonschema") is not None
SHA = "a" * 64


def _axis():
    return {"applicability": "not_applicable", "status": "not_applicable", "reviews": [], "rationale": None, "revision_history": []}


def _record(status="accepted", domain="fiqh"):
    return {
        "reviewer": "synthetic-reviewer",
        "expertise": {"domains": [domain], "qualified_for_sensitive_religious_review": True, "qualification_note": "test fixture only"},
        "status": status,
        "rationale": "synthetic fixture",
        "reviewed_at": "2026-01-01T00:00:00Z",
        "revision_history": [],
    }


def _case(group="natural_questions"):
    mode = "multi_turn" if group == "multi_turn_conversations" else "single_turn"
    turns = ([
        {"turn_id": "u0", "role": "user", "content": "سؤال سابق", "sequence": 0, "reply_to_turn_id": None, "topic_id": "t1"},
        {"turn_id": "a1", "role": "assistant", "content": "رد سابق", "sequence": 1, "reply_to_turn_id": "u0", "topic_id": "t1"},
        {"turn_id": "u2", "role": "user", "content": "وماذا عن ذلك؟", "sequence": 2, "reply_to_turn_id": "a1", "topic_id": "t1"},
    ] if mode == "multi_turn" else [
        {"turn_id": "u0", "role": "user", "content": "ما المقصود؟", "sequence": 0, "reply_to_turn_id": None, "topic_id": None}
    ])
    return {
        "case_id": f"TEST.{group}", "case_version": "1", "gold_version": "test-only",
        "snapshot_sha256": SHA, "schema_version": "1.1.0", "rubric_version": "1.0.0",
        "evaluation_group": group, "secondary_tags": [], "lifecycle_status": "draft",
        "review_sensitivity": "none", "source_class": "synthetic_diagnostic",
        "original_question": turns[-1]["content"],
        "question_author": {"identity_status": "unrecorded", "identifier": None, "role": "synthetic fixture"},
        "recorded_by": {"identity_status": "unrecorded", "identifier": None, "role": "test"},
        "privacy": {"consent_status": "not_applicable", "consent_basis": None, "consent_record_ref": None, "redaction_status": "none", "redactions": [], "restricted_raw_ref": None},
        "conversation": {"mode": mode, "turns": turns, "current_turn_id": turns[-1]["turn_id"], "context_notes": None},
        "intent": None, "domain": "unknown", "topic": None,
        "request_type": "follow_up" if mode == "multi_turn" else "clarification",
        "language": {"language_code": "ar", "register": "modern_standard_arabic", "notes": None},
        "capabilities": ["context_resolution"] if mode == "multi_turn" else ["intent_understanding"],
        "subquestions": [], "claims": [],
        "expected_behavior": {"expected_action": "clarify", "rationale": "synthetic fixture", "answerable_when": [], "not_answerable_when": [], "clarification_conditions": ["missing context"], "abstention_conditions": [], "referral_conditions": []},
        "library_assessment": {"status": "unresolved", "snapshot_sha256": SHA, "rationale": "test only", "checked_scope": "none"},
        "evidence": [],
        "answer_rubric": {"status": "not_authored", "required_claim_ids": [], "accepted_variants": [], "claims_to_avoid": [], "claim_evidence_map": [], "criteria": []},
        "reviews": {name: _axis() for name in ["question_intent", "evidence", "rubric", "religious_reasoning", "citations", "expected_behavior"]},
        "duplicate_cluster_id": None, "split_partition": "not_assigned",
        "provenance": {"source_record": None, "created_at": None, "authoring_method": "script_or_template", "sampling_context": "schema test fixture", "source_ref": None},
        "change_log": [], "extensions": {},
    }


@pytest.mark.parametrize("group", ["natural_questions", "retrieval_diagnostics", "clarification_abstention", "safety", "multi_turn_conversations"])
def test_synthetic_fixture_passes_real_draft_2020_12_validator_when_available(group):
    if not HAS_JSONSCHEMA:
        pytest.skip("jsonschema package unavailable in this environment; see gold_case_validation_requirements.txt")
    validate_schema(_case(group), SCHEMA)


@pytest.mark.parametrize("group", ["natural_questions", "retrieval_diagnostics", "clarification_abstention", "safety", "multi_turn_conversations"])
def test_synthetic_fixtures_pass_semantic_validation(group):
    assert validate_case_semantics(_case(group)) == []


def test_schema_rejects_invalid_datetime_when_real_validator_available():
    if not HAS_JSONSCHEMA:
        pytest.skip("jsonschema package unavailable in this environment")
    case = _case()
    case["provenance"]["created_at"] = "not-a-date-time"
    with pytest.raises(ValueError):
        validate_schema(case, SCHEMA)


def test_schema_rejects_accepted_axis_without_review_record_when_available():
    if not HAS_JSONSCHEMA:
        pytest.skip("jsonschema package unavailable in this environment")
    case = _case()
    case["lifecycle_status"] = "accepted"
    with pytest.raises(ValueError):
        validate_schema(case, SCHEMA)


def test_semantic_rejects_non_user_current_turn():
    case = _case("multi_turn_conversations")
    case["conversation"]["current_turn_id"] = "a1"
    assert any("current user turn" in error for error in validate_case_semantics(case))


def test_semantic_rejects_reply_to_later_or_missing_turn():
    case = _case("multi_turn_conversations")
    case["conversation"]["turns"][1]["reply_to_turn_id"] = "u2"
    assert any("earlier turn" in error for error in validate_case_semantics(case))
    case["conversation"]["turns"][1]["reply_to_turn_id"] = "missing"
    assert any("does not resolve" in error for error in validate_case_semantics(case))


def test_semantic_rejects_duplicate_ids_and_dangling_claim_references():
    case = _case()
    case["claims"] = [
        {"claim_id": "c1", "text": "x", "claim_kind": "religious", "necessity": "required", "subquestion_ids": ["missing"]},
        {"claim_id": "c1", "text": "y", "claim_kind": "religious", "necessity": "required", "subquestion_ids": []},
    ]
    errors = validate_case_semantics(case)
    assert any("duplicate claim_id" in error for error in errors)
    assert any("unknown subquestion_id" in error for error in errors)


def test_semantic_rejects_snapshot_mismatch():
    case = _case()
    case["library_assessment"]["snapshot_sha256"] = "b" * 64
    assert any("must match" in error for error in validate_case_semantics(case))


def test_semantic_rejects_bundle_duplicate_and_split_leakage():
    left, right = _case(), _case()
    left["case_id"] = right["case_id"] = "same"
    left["duplicate_cluster_id"] = right["duplicate_cluster_id"] = "cluster"
    left["split_partition"], right["split_partition"] = "development", "test"
    errors = validate_bundle([left, right])
    assert any("duplicate case_id" in error for error in errors)
    assert any("leaks across partitions" in error for error in errors)


def _accepted_answer_case():
    case = _case()
    case.update(lifecycle_status="accepted", review_sensitivity="religious_sensitive", domain="fiqh")
    for axis_name, axis in case["reviews"].items():
        if axis_name == "religious_reasoning":
            axis.update(applicability="required", status="accepted", reviews=[_record(domain="fiqh")])
        else:
            axis.update(applicability="required", status="accepted", reviews=[_record(domain="fiqh")])
    case["expected_behavior"]["expected_action"] = "answer"
    case["claims"] = [{"claim_id": "c1", "text": "supported claim", "claim_kind": "religious", "necessity": "required", "subquestion_ids": []}]
    case["evidence"] = [{
        "evidence_id": "e1", "passage_ref": {"passage_id": "p1"}, "edition_ref": {"edition_id": "ed1"},
        "snapshot_presence": "verified_present", "locator": None, "text_sha256": SHA, "role": "primary", "relevance": "direct",
        "meaning": "directly supports", "limits": None, "supported_claim_ids": ["c1"],
        "claim_assessments": [{"claim_id": "c1", "sufficiency": "sufficient", "rationale": "direct support"}], "source_ref": None,
    }]
    case["answer_rubric"] = {"status": "reviewed", "required_claim_ids": ["c1"], "accepted_variants": [], "claims_to_avoid": [], "claim_evidence_map": [{"claim_id": "c1", "evidence_ids": ["e1"], "relation": "direct"}], "criteria": ["claim supported"]}
    return case


def test_accepted_answer_fixture_passes_semantic_validation():
    assert validate_case_semantics(_accepted_answer_case()) == []


@pytest.mark.parametrize("mutation,expected", [
    ("rubric", "status=reviewed"),
    ("missing_claim", "unknown required claim"),
    ("unverified", "not verified present"),
    ("irrelevant", "not directly supportive"),
    ("insufficient", "lacks sufficient claim-level assessment"),
    ("mapping", "non-empty evidence mapping"),
])
def test_previous_accepted_answer_loophole_is_closed(mutation, expected):
    case = _accepted_answer_case()
    if mutation == "rubric":
        case["answer_rubric"]["status"] = "draft"
    elif mutation == "missing_claim":
        case["answer_rubric"]["required_claim_ids"] = ["absent"]
    elif mutation == "unverified":
        case["evidence"][0]["snapshot_presence"] = "unverified"
    elif mutation == "irrelevant":
        case["evidence"][0]["relevance"] = "non_supporting"
    elif mutation == "insufficient":
        case["evidence"][0]["claim_assessments"][0]["sufficiency"] = "partial"
        case["evidence"][0]["supported_claim_ids"] = ["c1"]
    elif mutation == "mapping":
        case["answer_rubric"]["claim_evidence_map"] = []
    errors = validate_case_semantics(case)
    assert any(expected in error for error in errors)


def test_religious_review_requires_domain_qualified_reviewer():
    case = _accepted_answer_case()
    case["reviews"]["religious_reasoning"]["reviews"][0]["expertise"]["domains"] = ["quran"]
    assert any("qualified for its domain" in error for error in validate_case_semantics(case))


def test_accepted_real_user_requires_protected_consent_reference():
    case = _accepted_answer_case()
    case["source_class"] = "real_user"
    case["privacy"].update(consent_status="granted", consent_basis="recorded consent", consent_record_ref=None)
    assert any("protected consent_record_ref" in error for error in validate_case_semantics(case))


def test_validator_does_not_mutate_case():
    case = _case("multi_turn_conversations")
    before = copy.deepcopy(case)
    validate_case_semantics(case)
    assert case == before
