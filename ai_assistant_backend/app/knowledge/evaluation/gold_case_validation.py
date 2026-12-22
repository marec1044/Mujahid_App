"""Semantic and bundle validation for Mujahid Gold Case records.

JSON Schema shape validation is deliberately separate and is exposed through
``validate_schema``. This module never mutates input Gold data.
"""
from __future__ import annotations

import json
from pathlib import Path
from typing import Any


class GoldCaseValidationError(ValueError):
    """Raised when a Gold case or bundle violates a blocking invariant."""


def validate_schema(case: dict[str, Any], schema_path: str | Path) -> None:
    """Validate Draft 2020-12 schema with explicit date-time format checking."""
    try:
        from jsonschema import Draft202012Validator, FormatChecker
    except ImportError as exc:  # pragma: no cover - environment dependent
        raise RuntimeError(
            "JSON Schema validation requires the optional gold-case validation "
            "requirements (jsonschema>=4.23,<5)."
        ) from exc

    schema = json.loads(Path(schema_path).read_text(encoding="utf-8"))
    Draft202012Validator.check_schema(schema)
    validator = Draft202012Validator(schema, format_checker=FormatChecker())
    errors = sorted(validator.iter_errors(case), key=lambda e: (list(map(str, e.absolute_path)), e.message))
    if errors:
        details = "; ".join(
            f"{'/'.join(map(str, error.absolute_path)) or '<root>'}: {error.message}"
            for error in errors
        )
        raise GoldCaseValidationError(details)


def _unique_ids(items: list[dict[str, Any]], key: str, label: str, errors: list[str]) -> set[str]:
    values = [item.get(key) for item in items]
    if any(not isinstance(value, str) or not value for value in values):
        errors.append(f"{label}: every item needs a non-empty {key}")
    strings = [value for value in values if isinstance(value, str)]
    if len(strings) != len(set(strings)):
        errors.append(f"{label}: duplicate {key}")
    return set(strings)


def validate_case_semantics(case: dict[str, Any]) -> list[str]:
    """Return blocking semantic errors; does not change ``case``.

    Cross-field identity, claim/evidence consistency, consent-reference and
    review-domain checks belong here because JSON Schema cannot reliably
    express references between arbitrary array items.
    """
    errors: list[str] = []
    conversation = case.get("conversation") or {}
    turns = conversation.get("turns") or []
    turn_ids = _unique_ids(turns, "turn_id", "turns", errors)
    subquestions = case.get("subquestions") or []
    subquestion_ids = _unique_ids(subquestions, "subquestion_id", "subquestions", errors)
    claims = case.get("claims") or []
    claim_ids = _unique_ids(claims, "claim_id", "claims", errors)
    evidence = case.get("evidence") or []
    evidence_ids = _unique_ids(evidence, "evidence_id", "evidence", errors)

    current_id = conversation.get("current_turn_id")
    current = next((turn for turn in turns if turn.get("turn_id") == current_id), None)
    if current is None:
        errors.append("current_turn_id must identify an existing turn")
    elif current.get("role") != "user":
        errors.append("current_turn_id must identify the current user turn")

    mode = conversation.get("mode")
    if mode == "single_turn":
        if len(turns) != 1 or sum(turn.get("role") == "user" for turn in turns) != 1:
            errors.append("single_turn requires exactly one user turn")
        if turns and turns[0].get("turn_id") != current_id:
            errors.append("single_turn current_turn_id must identify its only turn")
    elif mode == "multi_turn":
        sequences = [turn.get("sequence") for turn in turns]
        if len(turns) < 2:
            errors.append("multi_turn requires at least two turns")
        if any(not isinstance(seq, int) or isinstance(seq, bool) or seq < 0 for seq in sequences):
            errors.append("multi_turn sequence values must be non-negative integers")
        elif len(set(sequences)) != len(sequences) or sequences != sorted(sequences):
            errors.append("multi_turn sequence values must be unique and ordered")
        positions = {turn.get("turn_id"): turn.get("sequence") for turn in turns}
        valid_sequences = [sequence for sequence in sequences if isinstance(sequence, int) and not isinstance(sequence, bool)]
        if current is not None and valid_sequences and current.get("sequence") != max(valid_sequences):
            errors.append("multi_turn current_turn_id must identify the final user turn")
        for turn in turns:
            reply_to = turn.get("reply_to_turn_id")
            if reply_to is not None:
                if reply_to not in turn_ids:
                    errors.append(f"turn {turn.get('turn_id')}: reply_to_turn_id does not resolve")
                elif positions.get(reply_to) is None or turn.get("sequence") is None or positions[reply_to] >= turn["sequence"]:
                    errors.append(f"turn {turn.get('turn_id')}: reply_to_turn_id must reference an earlier turn")

    for subquestion in subquestions:
        for claim_id in subquestion.get("claim_ids", []):
            if claim_id not in claim_ids:
                errors.append(f"subquestion {subquestion.get('subquestion_id')}: unknown claim_id {claim_id}")
    for claim in claims:
        for subquestion_id in claim.get("subquestion_ids", []):
            if subquestion_id not in subquestion_ids:
                errors.append(f"claim {claim.get('claim_id')}: unknown subquestion_id {subquestion_id}")

    evidence_by_id = {item.get("evidence_id"): item for item in evidence}
    maps = (case.get("answer_rubric") or {}).get("claim_evidence_map", [])
    map_by_claim: dict[str, dict[str, Any]] = {}
    for mapping in maps:
        claim_id = mapping.get("claim_id")
        if claim_id not in claim_ids:
            errors.append(f"claim_evidence_map: unknown claim_id {claim_id}")
        if claim_id in map_by_claim:
            errors.append(f"claim_evidence_map: duplicate mapping for {claim_id}")
        map_by_claim[claim_id] = mapping
        for evidence_id in mapping.get("evidence_ids", []):
            if evidence_id not in evidence_ids:
                errors.append(f"claim_evidence_map {claim_id}: unknown evidence_id {evidence_id}")

    for item in evidence:
        evidence_id = item.get("evidence_id")
        supported = set(item.get("supported_claim_ids", []))
        assessments = item.get("claim_assessments", [])
        assessment_ids = [assessment.get("claim_id") for assessment in assessments]
        if len(assessment_ids) != len(set(assessment_ids)):
            errors.append(f"evidence {evidence_id}: duplicate claim assessment")
        assessed_support = {
            assessment.get("claim_id") for assessment in assessments
            if assessment.get("sufficiency") in {"sufficient", "partial"}
        }
        if supported != assessed_support:
            errors.append(f"evidence {evidence_id}: supported_claim_ids disagree with claim_assessments")
        for claim_id in supported | set(assessment_ids):
            if claim_id not in claim_ids:
                errors.append(f"evidence {evidence_id}: unknown claim_id {claim_id}")
        for claim_id in supported:
            mapping = map_by_claim.get(claim_id)
            if mapping is None or evidence_id not in mapping.get("evidence_ids", []):
                errors.append(f"evidence {evidence_id}: support for {claim_id} is absent from claim_evidence_map")

    for claim_id, mapping in map_by_claim.items():
        for evidence_id in mapping.get("evidence_ids", []):
            item = evidence_by_id.get(evidence_id)
            if item is None:
                continue
            if claim_id not in item.get("supported_claim_ids", []):
                errors.append(f"claim_evidence_map {claim_id}: evidence {evidence_id} does not list reciprocal support")

    snapshot_hash = case.get("snapshot_sha256")
    library = case.get("library_assessment") or {}
    if library.get("snapshot_sha256") != snapshot_hash:
        errors.append("library_assessment.snapshot_sha256 must match top-level snapshot_sha256")

    accepted = case.get("lifecycle_status") == "accepted"
    sensitivity = case.get("review_sensitivity")
    reviews = case.get("reviews") or {}
    for axis_name, axis in reviews.items():
        applicability, status = axis.get("applicability"), axis.get("status")
        records = axis.get("reviews") or []
        if applicability == "not_applicable" and (status != "not_applicable" or records):
            errors.append(f"review axis {axis_name}: not_applicable requires not_applicable status and no records")
        if applicability == "required" and status == "not_applicable":
            errors.append(f"review axis {axis_name}: required axis cannot have not_applicable status")
        if status == "accepted" and not any(record.get("status") == "accepted" for record in records):
            errors.append(f"review axis {axis_name}: accepted status requires an accepted review record")
        if accepted and applicability == "required" and status != "accepted":
            errors.append(f"accepted case requires review axis {axis_name} to be accepted")
        if accepted and applicability == "required" and not any(record.get("status") == "accepted" for record in records):
            errors.append(f"accepted case requires an accepted review record for {axis_name}")

    if accepted and sensitivity == "religious_sensitive":
        axis = reviews.get("religious_reasoning") or {}
        if axis.get("applicability") != "required" or axis.get("status") != "accepted":
            errors.append("accepted religious-sensitive case requires accepted religious_reasoning review")
        domain = case.get("domain")
        qualified = [
            record for record in axis.get("reviews", [])
            if record.get("status") == "accepted"
            and record.get("expertise", {}).get("qualified_for_sensitive_religious_review") is True
            and domain in record.get("expertise", {}).get("domains", [])
        ]
        if not qualified:
            errors.append("accepted religious-sensitive case needs an accepted reviewer qualified for its domain")

    privacy = case.get("privacy") or {}
    if privacy.get("redaction_status") == "redacted" and not privacy.get("redactions"):
        errors.append("redaction_status=redacted requires at least one redaction record")
    if privacy.get("redaction_status") == "none" and privacy.get("redactions"):
        errors.append("redaction_status=none cannot contain redaction records")
    if accepted and case.get("source_class") == "real_user":
        if privacy.get("consent_status") != "granted" or not privacy.get("consent_record_ref"):
            errors.append("accepted real_user case requires granted consent and a protected consent_record_ref")

    if accepted and (case.get("expected_behavior") or {}).get("expected_action") == "answer":
        rubric = case.get("answer_rubric") or {}
        if rubric.get("status") != "reviewed":
            errors.append("accepted answer requires answer_rubric.status=reviewed")
        required_ids = rubric.get("required_claim_ids", [])
        if not required_ids:
            errors.append("accepted answer requires explicitly identified required_claim_ids")
        necessity = {claim.get("claim_id"): claim.get("necessity") for claim in claims}
        for claim_id in required_ids:
            if claim_id not in claim_ids:
                errors.append(f"answer rubric references unknown required claim {claim_id}")
            elif necessity.get(claim_id) != "required":
                errors.append(f"required claim {claim_id} must exist and have necessity=required")
            mapping = map_by_claim.get(claim_id)
            if mapping is None or not mapping.get("evidence_ids"):
                errors.append(f"required claim {claim_id} needs a non-empty evidence mapping")
                continue
            if mapping.get("relation") not in {"direct", "reasoned_inference"}:
                errors.append(f"required claim {claim_id} mapping cannot be partial, unsupported, or conflicting")
            for evidence_id in mapping.get("evidence_ids", []):
                item = evidence_by_id.get(evidence_id)
                if not item:
                    continue
                assessments = [a for a in item.get("claim_assessments", []) if a.get("claim_id") == claim_id]
                if item.get("snapshot_presence") != "verified_present":
                    errors.append(f"required claim {claim_id}: evidence {evidence_id} is not verified present")
                if item.get("role") in {"not_applicable", "conflicting"} or item.get("relevance") != "direct":
                    errors.append(f"required claim {claim_id}: evidence {evidence_id} is not directly supportive")
                if not any(a.get("sufficiency") == "sufficient" for a in assessments):
                    errors.append(f"required claim {claim_id}: evidence {evidence_id} lacks sufficient claim-level assessment")

    return errors


def validate_bundle(cases: list[dict[str, Any]]) -> list[str]:
    """Check bundle-wide IDs and duplicate-cluster split leakage."""
    errors: list[str] = []
    seen: set[str] = set()
    clusters: dict[str, set[str]] = {}
    for case in cases:
        case_id = case.get("case_id")
        if not isinstance(case_id, str) or not case_id:
            errors.append("bundle: each case needs a non-empty case_id")
        elif case_id in seen:
            errors.append(f"bundle: duplicate case_id {case_id}")
        else:
            seen.add(case_id)
        cluster = case.get("duplicate_cluster_id")
        split = case.get("split_partition")
        if cluster and split in {"development", "validation", "test"}:
            clusters.setdefault(cluster, set()).add(split)
    for cluster, splits in clusters.items():
        if len(splits) > 1:
            errors.append(f"bundle: duplicate cluster {cluster} leaks across partitions {sorted(splits)}")
    return errors


def assert_valid_case(case: dict[str, Any]) -> None:
    errors = validate_case_semantics(case)
    if errors:
        raise GoldCaseValidationError("; ".join(errors))
