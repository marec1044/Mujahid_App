# Cloud Knowledge Retrieval Provider

## What this component does

`app.knowledge.retrieval.cloud_provider.CloudKnowledgeRetrievalProvider` is a read-only retrieval service used by `/v1/assistant/answer` in the normal Gemini runtime. It downloads eligible rows through the existing `SupabaseKnowledgeRepository` PostgREST client, writes an immutable JSONL cache generation, validates it by building the existing `LocalKnowledgeRetriever`, and atomically changes `active.json` only after the whole refresh succeeds.

`retrieve(query, RetrievalOptions(...))` returns `RetrievalResult` with status `success`, `no_results`, `unavailable`, or `cache_error`; hits preserve passage/work/edition identity, locator, original text, content hash, Quran/Hadith metadata, Hadith assessments, and taxonomy links. `top_k` is bounded to 1–100, defaults to 10, and ranking reuses FTS5 BM25 (or the existing lexical coverage option). This provider does not call Gemini or Query Understanding.

## Database fields and eligibility

The actual relationships are `source_editions.source_work_id → source_works.id` and `source_passages.source_edition_id → source_editions.id`. PostgREST reads `source_passages` with an `source_editions!inner(...)` embedding and these filters on every eligible-passage request:

```text
source_editions.rights_status=eq.approved
source_editions.review_status=eq.approved
source_editions.publication_status=eq.published
```

These filters are applied by PostgREST/PostgreSQL before rows enter the cache. The loader also checks returned edition statuses and all passage→edition→work identifiers; an unexpected, incomplete, or mismatched record rejects the staging generation instead of being silently dropped. It requests only citation/retrieval fields. Quran surah names are loaded separately because the schema does not declare a direct FK from the Quran metadata row to `quran_surahs`. Passage taxonomy links are embedded through `passage_taxonomies` and `taxonomies`.

The implementation uses the exact status names from `20261205000100_knowledge_library.sql`. It does not invent a `rag_release_status` field.

## Pagination and memory

The default page size is 500 and may be set from 1 to 1000. Pages use stable ascending UUID keyset pagination (`id > last_id`, `order=id.asc`), not growing offsets. The loader asks PostgREST for an exact eligible count before paging and again after paging, rejects duplicate/out-of-order IDs, and rejects an incomplete or changed corpus. Only one page of response rows is held at once while JSONL is streamed. The existing FTS5 index holds the searchable cache locally; there is no second ranking engine.

PostgREST does not provide a transaction snapshot across independent page requests. The before/after count and strict ordering catch ordinary concurrent changes, but cannot prove consistency if Cloud changes rows while preserving the same count. Run a refresh during a stable source window; a transaction-backed snapshot would require a different database interface/function and is outside this implementation.

## Cache lifecycle and failure states

The default directory is `ai_assistant_backend/.cache/knowledge-retrieval`; it is configurable. A content-addressed corpus JSONL is written to `.staging-*.jsonl`, fsynced, parsed into the existing FTS5 retriever, and checked for count/eligibility before activation. The completed file is renamed to `corpus-<sha256>.jsonl`; `active.json` is replaced atomically only after validation. The prior manifest is retained as `previous.json`, and the active/previous corpus generations are kept for recovery. Failed downloads or indexing remove the stage and preserve the last-known-good active manifest/cache.

State transitions:

| State | Request behavior |
|---|---|
| Verified active or previous cache exists | Load and use that generation for the Backend session. Do not contact Supabase or check a timer. |
| No verified local cache exists | Attempt one read-only Cloud refresh on the first knowledge request. If it fails, return `cache_error`/`unavailable`. |
| Backend process restart | Load and validate the persisted cache again. No Cloud refresh is needed while a valid generation exists. |
| New library sources were published | Run `python -m app.scripts.refresh_cloud_retrieval_cache`; it atomically publishes a new generation only after validation succeeds. |

`status.json` records the last attempt/outcome/failure category, page/record counts and duration; active manifest records `refreshed_at`, file hash and record count. Logs contain identifiers/counts and failure categories only—never secrets or full passage text. An async lock serializes refreshes within one provider instance. For deployments with multiple worker processes, use one process per cache directory or a separate `KNOWLEDGE_CACHE_DIR` per worker; cross-process cache locking is not provided.

In production, the cache session is one `CloudKnowledgeRetrievalProvider`
instance created inside the FastAPI lifespan (`app/main.py`). The persisted
manifest is loaded and validated on the first knowledge request, then the
in-memory FTS index remains fixed until that provider closes at application
shutdown. It is shared by requests handled by that worker; it is not scoped to
a user or conversation. There is no scheduled refresh or age-based expiry.
After an operator refresh publishes a new generation, restart each worker so
its in-memory index loads that generation.

The regression test `test_verified_cache_is_served_without_automatic_refresh_or_ttl`
loads a cache whose manifest timestamp is set to 2000, then makes two retrieval
queries while the repository factory is configured to fail if called. Both
queries succeed from the same verified local session with no Cloud access.

## Configuration

Required server-only values:

- `SUPABASE_URL`
- `SUPABASE_SECRET_KEY`

Optional retrieval settings (also listed as placeholders in `.env.example`):

- `KNOWLEDGE_CACHE_DIR` (default `.cache/knowledge-retrieval` under Backend root; relative paths resolve under Backend root)
- `KNOWLEDGE_CACHE_PAGE_SIZE` (default `500`, range `1..1000`)
- `KNOWLEDGE_RETRIEVAL_TIMEOUT_SECONDS` (default `40`)

The provider uses the existing `httpx` dependency and sends the Supabase secret only through the existing PostgREST adapter's `apikey` header. It does not use a client/anon key fallback. No dependency was added.

## Clean checkout setup and tests

From the repository root on Windows PowerShell:

```powershell
py -3.13 -m venv ai_assistant_backend\.venv
ai_assistant_backend\.venv\Scripts\python.exe -m pip install -r ai_assistant_backend\requirements.txt
Copy-Item ai_assistant_backend\.env.example ai_assistant_backend\.env
```

Fill the two server-only Supabase values in the ignored local `.env`. Do not commit it. The production app creates the provider when configured for Gemini; a verified persisted cache is loaded locally with no Cloud request. Only a missing or invalid cache triggers one read-only refresh. Use the provider's explicit refresh operation after new sources are published; a failed refresh preserves the verified active generation.

After intentionally importing new knowledge sources, run this one-shot read-only refresh from the Backend directory:

```powershell
.venv\Scripts\python.exe -m app.scripts.refresh_cloud_retrieval_cache
```

Run credential-free tests from the Backend directory:

```powershell
.venv\Scripts\python.exe -m pytest tests\test_cloud_knowledge_retrieval.py tests\test_local_retriever.py -q
```

The optional, limited Cloud check reads at most two passage pages and prints no passage body:

```powershell
.venv\Scripts\python.exe -m app.scripts.verify_cloud_retrieval_readonly
```

It checks the configured project host against the known project host and uses GET only. It is not required for CI.

## Shared-backend deployment

1. **Local developer:** works when dependencies are installed, server-only credentials are set, Cloud network access is available, and the cache directory is writable.
2. **Team leader clean checkout:** reproducible from tracked requirements and `.env.example`; the runtime cache is built from Cloud on first retrieval and must not be committed.
3. **Shared deployed backend:** not created by this repository change. Deployment must provide a reachable backend process, server-side secret key, Cloud read access under actual RLS/ACL settings, writable cache storage that survives restarts (or a safe cold refresh after restart), startup/health monitoring, and the desired worker/cache-directory model. No app/API deployment or credential provisioning occurred here.

Health for this component should report cache age and last outcome without exposing records or secrets. The existing `/health` endpoint was not changed.

## Known limits and deferred work

- A live read-only refresh completed on 2026-12-22: 89 pages, 44,421 eligible records, zero rejected, 182.142 seconds. A later refresh on the same day also completed with the same record count. A subsequent deliberate refresh failed (`SupabaseImportError`) and preserved the previous integrity-verified cache generation. Under the session policy, age alone does not invalidate that cache. Cloud eligibility filters, joins, and pagination were exercised by the successful refresh, but they have not been independently audited against a separate Cloud snapshot.
- The provider is instantiated by `main.py` in Gemini mode and passed to `AnswerQuestion`. It is not used when tests explicitly inject a provider.
- Evidence assessment and citation creation happen in `AnswerQuestion`; references can only be built from evidence IDs returned by this provider and accepted by the assessment.
- Source editions and permissions can change in Cloud after a cache is loaded. Such changes become visible only after a deliberate validated refresh and a new provider session; the current session keeps its verified snapshot.
