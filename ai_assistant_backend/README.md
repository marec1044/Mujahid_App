# Mujahid AI Assistant Backend

FastAPI service for the Mujahid AI Assistant. It supports a local mock provider and Google's Gemini Developer API through the official `google-genai` SDK. In Gemini mode, the answer endpoint uses the existing Cloud knowledge retrieval provider and grounded-answer pipeline. Hosted API requests verify Firebase ID tokens for the configured Firebase project; any valid signed-in Firebase account can use the endpoint. Conversation history is bounded session context and is not stored by the backend.

## Local setup

Python 3.11 or newer is required.

```powershell
py -3.11 -m venv .venv
.venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
pip install -r requirements.txt
Copy-Item .env.example .env
uvicorn app.main:app --reload
```

On macOS/Linux, create the environment with `python3 -m venv .venv` and activate it with `source .venv/bin/activate`. For a local server, configure the variables in `.env.example`; `.env` is ignored by Git. Pass an explicit provider to `create_app` in tests to disable hosted-request authentication. The API is at `http://127.0.0.1:8000`; interactive docs are at `/docs`. Run tests with `python -m pytest`.

## Provider configuration

The backend defaults to `AI_PROVIDER=gemini` and requires `GEMINI_API_KEY`; it fails startup when that key is absent instead of silently returning fixture answers. Set `AI_PROVIDER=mock` explicitly only for local fixture tests. No key belongs in source code or Flutter. `GEMINI_MODEL` defaults to `gemini-3.8-flash`, and can be changed in `.env` without a code change. `GEMINI_TIMEOUT_SECONDS` defaults to `90` seconds. This value configures both the Gemini HTTP client timeout (converted to milliseconds) and the local async wait timeout. Gemini request duration is logged on completion or failure; local timeout, Gemini HTTP 504, HTTP 429, and connection errors are recorded with distinct failure kinds. Automatic retries are disabled so each request has a clear single-attempt duration.

The selected model is currently listed as stable and supports text input and text output. Google's current pricing page lists standard-tier input and output as free of charge, subject to account-specific rate limits and availability. Google also indicates that free-tier inputs may be used to improve its products; review [Gemini API terms and pricing](https://ai.google.dev/gemini-api/docs/pricing) before sending sensitive questions. The model and its eligibility can change over time; the model name remains configurable without a code change.

## Architecture and answer behavior

- `app/api`: HTTP routes, request/response mapping, and error-to-status mapping.
- `app/schemas`: HTTP request validation and response schema.
- `app/application`: HTTP-independent use case and input model.
- `app/domain`: answer entities, provider-neutral errors, and abstract `LLMProvider` contract.
- `app/infrastructure`: `MockProvider` and `GeminiProvider` implementations.

The Application layer depends only on the provider contract. The Gemini adapter calls the official SDK asynchronously, requests JSON structured output, validates it, and converts it to the existing domain answer. It never accepts model-generated references: `references` remains empty and `sourceStatus` remains `unavailable`. A fixed Arabic notice explains that the generated text is general AI output, not a fatwa or verified religious citation. The prompt also prohibits invented sources and verbatim scripture/hadith quotations. This does not guarantee factual correctness; religious answers need independent review.

## Endpoints

### `GET /health`

Returns `{"status":"ok"}`.

### `POST /v1/assistant/answer`

Request: a trimmed `question` string from 3 to 2000 characters and optional bounded session context.

```json
{"question":"What does this refer to?","conversationHistory":[{"role":"user","text":"What is Ayat al-Kursi?"},{"role":"assistant","text":"A previous answer."}]}
```

`conversationHistory` accepts up to eight messages with `user` or `assistant`
roles. Each message is limited to 2,000 characters. This context is temporary
and is supplied by the Flutter session; it is not persisted by the backend.
The Flutter client forwards a Firebase ID token. The hosted API verifies its
signature, issuer, audience, expiry, and subject against `FIREBASE_PROJECT_ID`.
Any valid Firebase account for that project is accepted; no email allowlist or
verified-email requirement applies. Missing project configuration fails closed. See [the
integration guide](docs/assistant_flutter_integration.md) for local run
instructions and deployment configuration.

The response keeps the Flutter `AssistantAnswer` contract. Each segment type is one of `heading`, `paragraph`, `bullet`, `quotation`, `quranVerse`, `hadith`, or `explanation`. The Gemini adapter only accepts schema-valid segment types, never returns references, and sets `isMock` to `false`.

## Error contract

Errors use `{"error":{"code":"...","message":"...","details":[]}}`. Request validation failures return `422`. Provider errors map to:

| Error code | HTTP | Meaning |
|---|---:|---|
| `provider_unavailable` | 503 | Gemini service is unavailable |
| `provider_timeout` | 504 | Request timed out |
| `rate_limit_exceeded` | 429 | Rate limit or quota reached |
| `invalid_provider_response` | 502 | Response is empty, malformed, or invalid |
| `internal_error` | 500 | Unexpected internal failure |

Messages do not include credentials, raw provider error messages, or response payloads. The current tests use a mocked client; they do not make live API requests.

## Tanzil Quran ingestion

The first knowledge source loader validates the official Tanzil Uthmani/Hafs numbered text file. Place the unmodified download at `data/sources/quran/tanzil/quran-uthmani.txt`; see that folder's README for the expected edition, line format, attribution, and source terms.

From the `ai_assistant_backend` directory, validate the complete file without contacting Supabase:

```powershell
python -m app.scripts.import_tanzil_quran
```

The command is dry-run by default. Only add `--apply` after the source has passed review and the database permissions below are in place:

```powershell
python -m app.scripts.import_tanzil_quran --apply
```

The importer requires `SUPABASE_URL` and `SUPABASE_SECRET_KEY` in the backend environment or local ignored `.env`. This is a server-only Supabase secret API key. The PostgREST client sends it in the `apikey` header only, and selects the `knowledge` schema through `Accept-Profile` and `Content-Profile`; it does not send the secret as a Bearer token. Never put this key in Flutter or client-side code.

### Supabase API key transition

This code now expects `SUPABASE_SECRET_KEY`. To complete the environment migration, create a secret API key for the intended Supabase project, set it as `SUPABASE_SECRET_KEY` in the backend's private environment, restart the backend or shell, and run the local tests before any authorized connectivity check. Do not paste the key into source control, reports, command-line arguments, or client code. Keep the previous key active until the new key has been tested by an authorized operator; then revoke the exposed legacy key through Supabase's dashboard. This repository change does not create, test, or revoke Cloud keys.

### Database permissions prerequisite (not applied)

The knowledge migration revokes table privileges from the PostgreSQL `service_role` database role as well as `anon` and `authenticated`. The later Quran-surahs migration grants `USAGE` on the `knowledge` schema and `SELECT` on `quran_surahs` only; it does not grant access to the source-library tables. The importers therefore require the `knowledge` schema to be exposed in Supabase Data API settings and separately reviewed, narrowly scoped grants to the server-only database role used for the secret key for the tables they use. Do not grant these privileges to `anon` or `authenticated`. No permission SQL is included or executed by this task.

Each successful invocation records an `ingestion_runs` row and upserts the source edition, verse passages, and verse metadata using the existing unique keys. Re-running with the same source checksum and verse hashes skips unchanged passage text. It is designed for one importer process at a time; run records and partial counts make interrupted REST batches visible. The edition remains `rights_status=pending`, `review_status=pending`, and `publication_status=draft` until reviewed.

## QuranEnc Tafsir ingestion

The independent QuranEnc tafsir tools fetch the official QuranEnc version metadata and surah APIs. They validate the live version before processing content. The Moyassar command requires `arabic_moyassar` V1.0.1 and exactly one non-empty passage for each of 6,236 ayahs. The Saadi command requires `arabic_saadi` V1.0.0, preserves every returned block (including `0:0` blocks, overlapping blocks, and repeated ids), and verifies complete ayah coverage. Each run prints SHA-256 values for the fetched API responses and a stable checksum of the passages.

Both commands are dry-run by default and do not load `.env` or contact Supabase in that mode:

```powershell
python -m app.scripts.import_quranenc_moyassar
python -m app.scripts.import_quranenc_saadi
```

To explicitly request writes later, append `--apply` to either command. The project has approved both tafsirs scientifically within the library's Sunni-content policy. This approval is recorded as `review_status=approved`; it is separate from QuranEnc rights clearance. Oral permission is recorded as reported oral permission in edition review notes; no written license is claimed. Rights remain `rights_status=pending`, and publication remains `publication_status=draft` until rights clearance. This uses the existing `knowledge.source_works`, `source_editions`, `source_passages`, and `ingestion_runs` tables. Tafsir text goes only into `source_passages.original_text`; the source's structured coordinates and original API record/block are retained in its JSONB `locator`. Tafsir rows use `passage_type=tafsir`. `quran_passage_metadata` is not written. No migration is required by the current schema.

Run only one importer at a time. `source_editions` and `source_passages` have unique keys, but `source_works` has no unique constraint in the current schema; concurrent first imports can race between lookup and insert and create duplicate work rows. The adapter rejects metadata-mismatched work rows, rights-restricted/denied or archived editions, and stale passage keys that are absent from a refreshed source. It does not delete rows. It records the project's scientific approval but does not filter or rewrite QuranEnc text.

Run the mocked validation suite with `python -m pytest tests/test_quranenc_tafsir_import.py -q`. Tests do not call QuranEnc or Supabase.

An administrator may review and apply grants separately when the project is ready. This is documentation only; it was not executed:

```sql
GRANT USAGE ON SCHEMA knowledge TO service_role;
GRANT SELECT, INSERT, UPDATE ON TABLE
  knowledge.source_works,
  knowledge.source_editions,
  knowledge.source_passages,
  knowledge.quran_passage_metadata,
  knowledge.ingestion_runs
TO service_role;
```

No permission is granted to `anon` or `authenticated`; there is no `DELETE` grant. These table grants are still subordinate to keeping the secret API key server-side because its elevated database role bypasses RLS and may have other project privileges. Supabase documents the required custom-schema profile headers and schema exposure settings in [Using Custom Schemas](https://supabase.com/docs/guides/api/using-custom-schemas).

## Open Hadith Data - Sahih al-Bukhari

The standalone Bukhari importer accepts only the pinned Open Hadith Data `v0.1.0` release archive. It validates the archive hash, `manifest.json`, the compressed `jsonl/bukhari.jsonl.gz` hash, Shamela edition ID 1681, all 7,481 JSONL records, unique original IDs, and non-empty full text. The source archive stays at the path supplied by the operator; the importer does not copy it into the project.

The default command is a local dry run. It does not load `.env` or contact Supabase:

```powershell
python -m app.scripts.import_open_hadith_bukhari --archive C:\path\outside\project\open-hadith-data-0.1.0.zip
```

The explicit `--apply` flag is implemented for a later, separately approved run. Do not use it before approval. The edition metadata records that permission was reported orally by the Mujahid team lead as granted by the repository owners, conditional on attribution; it does not claim a written license. `rights_status` records the reported permission as approved, `review_status` remains `pending`, and publication remains `draft`.

Before creating any work, edition, run, or passage rows, `--apply` performs a read-only PostgREST preflight against the required tables and columns. This verifies schema exposure and SELECT access; it cannot prove INSERT/UPDATE grants without writing. A later write denial can still occur, and PostgREST calls are not transactional. A failure may leave a work, edition, run, or some passage batches behind. The importer records a failed/partial run when it can; if the status update also fails, inspect the run and stable passage keys before retrying. A same-release retry skips byte-for-byte matching rows and refuses to overwrite a mismatching row. It never deletes rows. A timeout after a committed request can leave counters uncertain; verify actual passage rows before interpreting run counts.

Before creating a new `ingestion_runs` row, the importer checks for existing `queued` or `running` runs for the edition and stops if one exists. Resolve that run by comparing its counters with stored passage keys before retrying. Resolved `partial` or `failed` runs can be retried after the importer confirms stored rows match the pinned source.

Every passage keeps the exact source `text` in `source_passages.original_text`; its SHA-256 is over UTF-8 bytes without Unicode normalization. `passage_key` includes the release and original source ID. The JSONB locator retains the original ID, edition, printed/sub-numbers, alternate references, kitab/bab, locations, source narrator metadata, and source isnad/matn fields including their method and confidence. Source-marked splits are flagged separately from heuristic splits; the full text remains authoritative. No hadith grades or takhrij are inferred. Narrator metadata is retained only when supplied by the source, without generating or resolving identities.

The existing `hadith_metadata` unique index prohibits repeated `(edition, numbering_scheme, hadith_number)` values, while this release has repeated printed numbers. To preserve all rows without a schema change, the importer keeps numbering systems and source identifiers in `locator` and does not populate `hadith_metadata`. A future first-class relational representation of multiple numbering values/splits would need a reviewed schema change. The current import can use `source_works`, `source_editions`, `source_passages`, and `ingestion_runs`; no Migration is included or applied.

The edition metadata identifies the source edition with the release's Shamela ID 1681. The source does not establish the print publisher in the fields validated by this importer, so `source_editions.publisher` is left `NULL` rather than filled with the repository name or an inferred publisher.

The repository release declares CC BY 4.0 for its project-produced documentation, curation, collation decisions, and corrections; this importer does not claim that CC BY licenses the underlying edition text. Reuse permission is recorded as reported oral permission subject to attribution, not as a written license. Attribution includes samt-qa, the repository, and release v0.1.0. The reported permission is reflected in `rights_status=approved`; this does not mark the content reviewed or published. Review remains pending and publication remains draft.

Run only one Bukhari importer process at a time. Passage and edition keys have database uniqueness constraints, but `source_works` has no unique constraint in the current migration, so concurrent first-time runs from separate processes could create duplicate work rows. The existing schema cannot fully prevent that race without a reviewed database constraint or serialized operations. Do not run concurrent imports.

## Open Hadith Data - Sahih Muslim

The independent Muslim importer accepts the pinned Open Hadith Data `v0.1.0` archive. Its expected base edition is Shamela ID 711 (`صحيح مسلم - ط التركية`); Shamela ID 1727 (`صحيح مسلم - ت عبد الباقي`) is only the second collation witness. It validates the archive, manifest and `jsonl/muslim.jsonl.gz` SHA-256 values, manifest count and edition ID, all 7,733 records, unique source IDs, nullable or repeated numbering, and non-empty source text. The archive stays at the supplied path and is not copied into the project.

The command is a local dry run by default and does not load `.env` or contact Supabase:

```powershell
python -m app.scripts.import_open_hadith_muslim --archive $env:TEMP\open-hadith-v0.1.0-audit\open-hadith-data-0.1.0.zip
```

Run the Muslim-only tests locally with:

```powershell
python -m pytest tests/test_open_hadith_muslim_import.py -q
```

The later write path requires the explicit `--apply` flag. Edition metadata records that the Mujahid team lead reported oral permission from the Open Hadith Data repository owners for the repository, including Muslim, conditional on attribution to samt-qa / open-hadith-data and release v0.1.0. This is not described as written permission. The importer records `rights_status=approved` on the basis of that reported oral permission, while `review_status=pending` and `publication_status=draft` remain unchanged. No text is published or scientifically approved by the importer.

The repository's v0.1.0 `LICENSE-DATA.md` applies CC BY 4.0 to the repository's own documentation, record structure, collation results and corrections. It does not grant rights in the underlying Shamela source files, and `PROVENANCE.md` explicitly leaves publication rights for the digitized Shamela 711 source unresolved. The reported oral permission is recorded separately; CC BY 4.0 is not represented as a license for the underlying Shamela text or edition material. Confirm the project's distribution conditions before making this edition publicly available.

Each passage stores the release's full `text` value in `source_passages.original_text` exactly as decoded from JSON, without Unicode normalization. The locator retains the original JSONL record line and the complete structured record, with `text_plain` separately identified for search use. It preserves source IDs (including `.2` suffixes and `u...` IDs), `numbers`, alternate `refs`, `kitab`, `bab`, `loc`, edition, narrator data, isnad/matn fields, method, confidence and any other source fields. Similar texts and repeated numbers are not merged. `passage_type=hadith`; the importer does not write `hadith_metadata`, infer missing numbers, or invent grades or takhrij.

The existing `source_works`, `source_editions`, `source_passages`, and `ingestion_runs` tables are sufficient; no migration is used. `source_editions` and `source_passages` have unique keys used for stable edition and passage identity. `source_works` has no unique constraint in the current migration, so concurrent first imports from separate processes can race while creating the work. Run only one Muslim importer process at a time. Passage batches use stable keys and ignore duplicate conflicts; a failed or interrupted PostgREST run can leave verified partial rows, which a subsequent run checks against the pinned source before skipping them. No rows are deleted or overwritten.

## OpenITI - al-Arba'in al-Nawawiyya

The pinned source file is preserved byte-for-byte at `data/sources/hadith/openiti/0676Nawawi.ArbacunaNawawiyya.Shamela0012836-ara1.mARkdown`. It is OpenITI ID `0676Nawawi.ArbacunaNawawiyya.Shamela0012836-ara1`, pinned to commit `6dca5e250b9e4405b93c4a5e73cfffdef5d7fef7`, SHA-256 `bd24252bb5baa7175e504fc36536c62b9d797a662c1965a7ed520c8d79ba7431`, 36,708 bytes. The source sidecar `data/sources/hadith/openiti/README.md` records attribution and rights notes. OpenITI declares CC BY-NC-SA 4.0 for its corpus; attribution, non-commercial use, ShareAlike for adaptations, and change notices apply. The corpus license is not asserted to clear all third-party rights in the digital transcription or print edition. Therefore the edition remains `rights_status=pending`, `review_status=pending`, and `publication_status=draft` pending rights-scope review; no legal clearance is implied.

This source contains exactly one author preface and 42 hadiths. The standalone chapter mentioned in the preface as `ضبط خفي ألفاظها` is absent from the pinned file; the importer does not create a fictional chapter. Each `source_passages.original_text` contains the exact mARkdown section, including its heading, line breaks, page/OpenITI markers, punctuation, and diacritics. The untouched full source file is also retained and checksummed. The locator records source identity, line/page markers, exact takhrij lines, and exact grading statement lines. All 42 hadith units have source/takhrij lines; 14 units contain explicit grading phrases. Only six source lines explicitly name al-Tirmidhi and qualify for `hadith_assessments`; unnamed grades remain in the locator and are not assigned an assessor. Hadith 27's grade is explicitly scoped to its second narration. No grade is inferred from the introduction or propagated to the whole book.

The importer creates 43 passages, `hadith_metadata` rows for hadiths 1-42 only, and assessment rows only where all required attribution fields are explicit. The preface has `passage_type=preface` and no `hadith_metadata`. Stable passage keys, content hashes, exact locators, and deterministic assessment UUIDs support retries without rewriting matching content. Existing conflicting passages or metadata stop the run; extra rows are never deleted. `ingestion_runs` counters count passages, while relationship rows are verified separately. PostgREST writes are not transactional: work/edition creation happens before the run row, so an early failure may leave those identified rows without a run; later interruptions can leave a `partial` run and committed passage/relationship rows. Inspect stored keys and deterministic IDs before retrying. A timeout can leave counters at their last confirmed values even if the server committed the request. Run one importer process at a time because `source_works` has no unique title constraint in the current schema.

Dry run is the default and reads only the local pinned file; it does not load `.env` or contact Supabase:

```powershell
python -m app.scripts.import_openiti_nawawi_arbaeen
```

To use another local copy of the exact pinned file:

```powershell
python -m app.scripts.import_openiti_nawawi_arbaeen --source-file C:\path\to\source.mARkdown
```

Run the local tests with:

```powershell
python -m pytest tests/test_openiti_nawawi_arbaeen_import.py -q
```

`--apply` is implemented only as a later explicit path and is not part of the setup or test commands. Do not use it before separate review and approval.

Schema compatibility was checked against `supabase/migrations/20261205000100_knowledge_library.sql`, not by connecting to Supabase Cloud. That migration enables RLS and revokes all table privileges from `service_role`; the later Quran-surah migration grants only `SELECT` on `knowledge.quran_surahs`. No write grant for this hadith workflow is present in the inspected migrations. The script's read-only preflight cannot prove write privileges, so this setup must not be treated as confirmation that Cloud `--apply` will succeed. No grants or RLS settings were changed.

## Jaguar Hisn al-Muslim (v1.1.0)

The Hisn importer reads the `collections-json.zip` release asset from [Jaguar16/open-hadith-data v1.1.0](https://github.com/Jaguar16/open-hadith-data/releases/tag/v1.1.0) and verifies the pinned archive and `hisn.json` SHA-256 values before parsing. The audited release contains 132 Arabic chapter titles and 268 dua records. `text_ar` is kept verbatim in `source_passages.original_text`; English translation, transliteration, and English context fields are excluded. The source `dua_number` remains a string, including the ID `75a`. Records with identical Arabic text remain separate when their source identifiers differ.

Each locator retains the source dua identifier, chapter number and Arabic title, `reference`, `hisn_reference`, source URL, release metadata, and the original source fields except excluded English translation/transliteration fields. A short source reference is not converted into a `hadith_assessments` row.

Reuse permission from Jaguar repository owners was reported to Mujahid subject to attribution and non-commercial use. The importer records those conditions without calling them a written license. The [Jaguar data-license note](https://github.com/Jaguar16/open-hadith-data/blob/v1.1.0/DATA_LICENSE.md) describes the structured dataset as CC0 and claims public-domain status for old Arabic hadith text, but that does not independently settle rights in this authored book's particular digital edition or presentation. Thus `rights_status=pending`, `review_status=pending`, and `publication_status=draft`.

Local Dry Run and test commands (keep the release archive in TEMP):

```powershell
python -m app.scripts.import_jaguar_hisn --archive "$env:TEMP\mujahid_hisn_audit_v110\collections-json.zip"
python -m pytest tests/test_jaguar_hisn_import.py -q
```

The default command does not contact Supabase. This task does not run `--apply`, SQL, or migrations.
## Cloud knowledge retrieval provider

The answer API uses the read-only provider in `app.knowledge.retrieval.cloud_provider`. It loads the verified local runtime cache and uses the existing SQLite FTS5/BM25 ranker without a periodic Cloud refresh. It downloads eligible passages from PostgREST only when no verified local cache exists. A deliberate refresh can be run after publishing new library sources. See [`docs/cloud_knowledge_retrieval.md`](docs/cloud_knowledge_retrieval.md) for cache behavior, verification, and deployment requirements.

It requires server-side `SUPABASE_URL` and `SUPABASE_SECRET_KEY`. The cache settings are `KNOWLEDGE_CACHE_DIR`, `KNOWLEDGE_CACHE_PAGE_SIZE` (default 500, maximum 1000), and `KNOWLEDGE_RETRIEVAL_TIMEOUT_SECONDS` (default 40). Runtime cache files live under ignored `.cache/` by default.

Credential-free provider tests:

```powershell
.venv\\Scripts\\python.exe -m pytest tests\\test_cloud_knowledge_retrieval.py tests\\test_local_retriever.py -q
```
