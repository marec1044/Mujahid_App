# Mujahid Assistant Answer API Contract

Status: proposed stable wire contract for Flutter Data Source integration. The FastAPI implementation and fixtures below are the source of truth; Flutter is not modified here. Examples are synthetic contract fixtures, not religious content or real source records.

## Request

`POST /v1/assistant/answer` with `Content-Type: application/json`.

```json
{"question":"ما معنى الصبر؟"}
```

`question` is required, a string after trimming, 3–2000 characters. Unknown request fields are currently ignored by Pydantic. The endpoint accepts one question only. Conversation IDs, user IDs, history, and persistence are intentionally not part of this contract; Firebase/Auth ownership and context format remain a coordination decision.

## Successful HTTP response (200)

Every 200 response has these top-level fields:

| Field | Type | Required | Meaning |
|---|---|---:|---|
| `segments` | array of `{type:string,text:string,evidenceIds?:string[]}` | yes | Ordered Arabic answer/notice pieces. `type` is one of `heading`, `paragraph`, `bullet`, `quotation`, `quranVerse`, `hadith`, `explanation`. |
| `references` | array of reference objects | yes | Structured source records constructed by Backend from source passages, not model-authored. Empty when no citation is exposed. |
| `sourceStatus` | `available` \| `unavailable` | yes | Whether this response exposes usable source references. It is not a statement about library-wide coverage. |
| `isMock` | boolean | yes | True only for mock/demo output. |
| `needsClarification` | boolean | yes | Whether the answer asks the user for clarification. |
| `retrievalStatus` | enum below | yes | Retrieval/evidence outcome. |
| `answerStatus` | `not_used` \| `answered` \| `clarification_required` \| `abstained` | yes | User-facing outcome. |

Answered segments must each carry one or more unique `evidenceIds`. Their union must equal the unique `sourceId` values in `references`; each grounded reference also requires `sourceWorkId` and `sourceEditionId`. Null optional fields are omitted by FastAPI. Empty optional strings/empty locator objects are invalid. The API does not claim that this structural relationship proves semantic entailment; it only ensures traceability to accepted source passages.

Reference fields:

| Field | Type | Required | Notes |
|---|---|---:|---|
| `title`, `details` | string | yes | Display labels. Backend-derived from work/edition identity. |
| `isMock` | boolean | yes | Must be false for Cloud-grounded references. |
| `sourceId`, `sourceWorkId`, `sourceEditionId` | string or omitted | no | Passage/work/edition identities. All present for grounded answer references. |
| `quotedText`, `position`, `sourceType`, `workType`, `locator` | string/object or omitted | no | Only emitted when source data exists. `locator` preserves structured source position. |
| `hadithNumber`, `numberingScheme`, `bookReference`, `chapterReference` | string or omitted | no | Source values only; no inferred values. |
| `surahNumber`, `ayahNumber` | integer or omitted | no | Quran metadata only when available. |

## Status vocabulary and behavior

`retrievalStatus`: `not_used`, `unavailable`, `no_results`, `insufficient_evidence`, `conflicting_evidence`, `clarification_required`, `sufficient`.

| Case | `answerStatus` | `retrievalStatus` | Source / citation behavior |
|---|---|---|---|
| Grounded answer | `answered` | `sufficient` | `sourceStatus=available`; every segment cites accepted IDs; references are source-derived. |
| No matching passages | `abstained` | `no_results` | No references; explanatory segment only. |
| Retrieval/cache unavailable | `abstained` | `unavailable` | No references; no religious answer is generated. |
| Retrieved evidence insufficient | `abstained` | `insufficient_evidence` | No references are exposed as support for an answer. |
| Evidence conflict | `abstained` | `conflicting_evidence` | No conclusive generated answer; no references are currently exposed. |
| Clarification before evidence search | `clarification_required` | `clarification_required` | `needsClarification=true`; no references. |
| Legacy/mock provider path without RAG | `not_used` | `not_used` | Demonstration response only; never claim it is grounded. |

For clarification requested by the answer model after evidence evaluation, current code may return `answerStatus=clarification_required`, `needsClarification=true`, and `retrievalStatus=sufficient`; any displayed references still have to match the segment evidence IDs. This is distinct from clarification before retrieval.

## Error responses

Errors do not use the 200 response shape. They use:

```json
{"error":{"code":"provider_timeout","message":"The answer provider timed out.","details":[]}}
```

| HTTP | `error.code` | Meaning |
|---:|---|---|
| 422 | `validation_error` | Missing/invalid request, including question length/type. `details` identifies fields. |
| 429 | `rate_limit_exceeded` | Provider rate limit. |
| 502 | `invalid_provider_response` | Invalid provider output or rejected request. |
| 503 | `provider_unavailable` | Provider unavailable. |
| 504 | `provider_timeout` | Provider timeout. |
| 500 | `internal_error` | Sanitized unexpected/internal failure. |

Messages/details are safe public text; clients must branch on HTTP status and `error.code`, not parse the message. Retrieval unavailability is a normal 200 abstention state; it is distinct from an API/provider error.

## Flutter mapping and integration boundary

| Backend field | Current Flutter counterpart | Integration action |
|---|---|---|
| `segments[].type`, `text` | `AssistantAnswerSegment.type`, `.text` | Direct mapping; enum spellings currently align. Preserve order. |
| `segments[].evidenceIds` | None | Add optional immutable IDs to the data model; use to associate a segment with references. |
| `references[].title`, `details`, `isMock` | Existing reference fields | Direct mapping. |
| reference identity/type/locator/number fields | None | Add optional structured properties to models; render only available values, with no invented locator. |
| `sourceStatus` | `AssistantSourceStatus` | Direct enum mapping. |
| `needsClarification` | `AssistantAnswer.needsClarification` | Direct mapping; render existing clarification affordance. |
| `answerStatus`, `retrievalStatus` | None | Add enums to the Flutter data model; distinguish clarification, abstention, unavailable, no-results, insufficient, and conflict without parsing answer text. |
| error envelope | Existing generic cubit failure | Data Source maps status/code to typed failure; Cubit/UI can keep its generic failure state initially, with more specific messaging as a UI decision. |
| request `question` | send-message use case text | Direct mapping. No conversation context fields yet. |

Current Flutter still uses `MockAssistantDataSource` through `AssistantChatCubitFactory`; there is no HTTP Data Source. Existing UI renders ordered answer segments and source title/details, and has a clarification indicator. It does not currently expose structured per-segment citation mapping, retrieval outcome distinctions, or detailed locators. No Backend field forces Gemini/Retrieval internals into the UI.

## Firebase and future conversation context

Backend does not create or persist conversations. The future Flutter Data Source may send a conversation identifier and a bounded ordered context only after Abdullah's Firebase/Auth contract and ownership are agreed. The request should then add explicitly versioned optional fields (for example authenticated conversation identity plus prior role/content turns); user identity should come from verified auth, not a client-supplied trusted ID. This extension requires a coordinated contract revision and tests; it is not silently accepted as part of today's one-question API.

## Contract fixtures and verification

Synthetic JSON fixtures live in `tests/fixtures/assistant_answer_api/`: request, answered, no-results, retrieval-unavailable, insufficient-evidence, conflict, clarification, and provider-timeout error. `tests/test_answer_api_contract.py` validates the request and every 200 fixture against Pydantic and checks citation consistency failures. `tests/test_api.py` exercises the real route's status codes and sanitized provider error envelopes.

## Stability decision

The one-question request, response status enums, ordered segment structure, and source-reference identity are stable enough to start Flutter Data Source and model work. Before full conversation integration, the remaining explicit coordination decision is Firebase authentication and conversation-context ownership/shape. Per-segment IDs let Flutter render citations without parsing answer text. Semantic correctness of the mapping between a claim and its cited passage remains a separate evaluation problem, not proven by this schema.
