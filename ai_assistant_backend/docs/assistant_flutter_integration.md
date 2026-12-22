# AI Assistant integration

## Runtime flow

`AssistantChatCubitFactory` is the normal Flutter composition point. It injects
`HttpAssistantAnswerDataSource`; test screens may explicitly inject a test data
source. The data source sends the current question and up to eight recent
`user`/`assistant` messages to `POST /v1/assistant/answer`. The factory accepts
an optional `AssistantTokenProvider` and forwards its token in the Authorization
header. The application composition root supplies the signed-in Firebase user's
ID token. Hosted API requests verify the token's signature, issuer, audience,
expiry and verified email, then require the email to appear in
`ASSISTANT_ALLOWED_EMAILS`. Missing hosted authentication configuration fails
closed. The explicitly injected test app bypasses this requirement for offline
tests.

The conversation transcript is held by the current Flutter session repository.
It is not written to Firestore or restored after app restart. A new conversation
passes an empty history. Backend request validation rejects more than eight
history items, roles other than `user`/`assistant`, empty text, and text longer
than 2,000 characters. The current question is sent separately and is not
duplicated in the history list.

Gemini Query Understanding classifies a message before retrieval. An `OTHER`
intent uses the general language model without religious retrieval. A validated
semantic clarification is returned before retrieval. Religious requests
continue through local FTS5 retrieval, evidence
assessment, grounded generation, and citation validation. There is no local
dictionary of small talk or fixed zakat response. If semantic analysis is
unavailable, the conservative lexical fallback does not invent a clarification.
In Gemini mode, the answer endpoint fails closed if no integrity-verified local
cache is available and the one-time initialization refresh fails. A verified
cache is reused for the Backend provider session without a TTL refresh.

## Local run

1. Create a private `ai_assistant_backend/.env` from `.env.example`. Set
   `AI_PROVIDER=gemini`, `GEMINI_API_KEY`, `SUPABASE_URL`, and
   `SUPABASE_SECRET_KEY`. Missing credentials fail startup instead of selecting
   Mock. Keep secrets on the backend only. `AI_PROVIDER=mock` is for explicit
   local fixture testing.
2. Start the backend from `ai_assistant_backend`:

   ```powershell
   .\.venv\Scripts\python.exe -m uvicorn app.main:app --host 127.0.0.1 --port 8000
   ```

3. Start the assistant preview from the repository root:

   ```powershell
   flutter run --no-pub -d edge -t lib/assistant_preview_main.dart --web-hostname localhost --web-port 5000 --dart-define=ASSISTANT_API_BASE_URL=http://127.0.0.1:8000
   ```

   Set `ASSISTANT_CORS_ALLOW_ORIGINS=http://localhost:5000` for that local
   backend process. Every platform requires an explicit API base URL; the
   assistant has no loopback or emulator-host fallback. For an Android
   emulator with a backend on the development machine, use
   `--dart-define=ASSISTANT_API_BASE_URL=http://10.0.2.2:8000`. A physical
   device or team build needs the real reachable HTTPS service URL, for example:

   ```powershell
   flutter run --dart-define=ASSISTANT_API_BASE_URL=https://<deployed-backend-host>
   flutter build apk --release --dart-define=ASSISTANT_API_BASE_URL=https://<deployed-backend-host>
   ```

   Configure the matching web origin in backend CORS for Flutter web. The app
   does not use a developer-machine address by default. Do not use a plain
   HTTP URL for a deployed service.

## Free Render deployment

The repository root contains `render.yaml`; select **New → Blueprint** in
Render and connect this repository. The blueprint uses the free Docker web
service and health-checks `/health`. Free services sleep after 15 minutes of
inactivity, so the first request after a pause can be slow.

During setup, provide these service environment values in Render's dashboard:

- `GEMINI_API_KEY`: the backend-only Gemini key.
- `SUPABASE_URL` and `SUPABASE_SECRET_KEY`: the backend-only retrieval access.
- `ASSISTANT_ALLOWED_EMAILS`: comma-separated, verified Firebase email
  addresses allowed to use the assistant.

`FIREBASE_PROJECT_ID` is set in the blueprint. The answer endpoint validates
Firebase ID tokens and rejects accounts outside the email allowlist. Keep all
provider and Supabase credentials in Render's environment settings; never
commit them or put them in Flutter.

Once Render reports the service healthy, use its HTTPS origin (without a path)
to run or build the phone app:

```powershell
flutter run --dart-define=ASSISTANT_API_BASE_URL=https://<render-service>.onrender.com
flutter build apk --release --dart-define=ASSISTANT_API_BASE_URL=https://<render-service>.onrender.com
```

## Verification

Backend tests: `python -m pytest` from `ai_assistant_backend`.

Flutter tests: `flutter test --no-pub test/features/ai_assistant` from the
repository root.

HTTP mock tests validate request/response mapping only. They do not establish
that Gemini, Supabase retrieval, Firebase authentication, or a full live UI
journey works. Record direct API smoke tests separately from a UI journey; an
HTTP 200 alone does not prove grounded answer quality.

## Live end-to-end acceptance status (2026-12-22)

The read-only Cloud verifier's explicit refresh failed before fetching a page
(`SupabaseImportError`, 0 pages, 0 records); it preserved the existing local
cache. Production retrieval does not refresh a valid cache by age. The Q014
diagnostic runner's old five-minute gate was removed; it now validates the
pinned fingerprint and corpus integrity, then uses the local cache without a
Cloud client. Its real run verified the 44,421-record cache (about 4.2 hours
old) and retrieved 16 ranked hits from 26,817 candidates across eight source
editions, all marked approved/approved/published in the cached records. The
pinned gold passage was retrieved at rank 6. Gemini network calls for query
understanding and evidence assessment both failed with `ConnectError` (about
4.5s and 4.0s); therefore no evidence was accepted and no answer or references
were produced. The Flutter device journey remains separate.

| Scenario | Required live check | Result |
| --- | --- | --- |
| A | Direct Islamic question, retrieval, Gemini answer and UI references | BLOCKED at Gemini: two `ConnectError`s; retrieval returned 16 hits, but no answer or UI result |
| B | Question needing evidence from multiple sources | BLOCKED: no Gemini response; scenario-specific answer was not produced |
| C | Fiqh question using an eligible published edition | BLOCKED: no live Gemini response |
| D | Follow-up using the preceding transcript | BLOCKED: no live first answer to follow up on |
| E | Ambiguous question and clarification | BLOCKED: no Gemini response to classify the question |
| F | Unsupported question and safe abstention | BLOCKED: evidence assessment could not complete without Gemini |
| G | Real Gemini timeout/provider failure | BLOCKED: a real connection failure occurred, but HTTP/UI failure handling and timeout were not exercised |
| H | Backend/network failure displayed in Flutter | BLOCKED: no attached device and no reachable shared API URL |
| I | Returned references trace to retrieved and accepted records | BLOCKED: no live evidence records |

Offline unit/contract coverage is separate: the Backend suite passed 478 tests
(7 skipped); Flutter AI Assistant tests passed 42; Flutter Analyze passed.
These results do not replace the blocked live acceptance checks.

## Deferred work and known boundary

- Firestore persistence and session restoration remain deferred.
- Flutter now sends the signed-in Firebase user's ID token automatically. The
  hosted API verifies the token and requires the verified email to appear in
  `ASSISTANT_ALLOWED_EMAILS`; that Render environment value still needs the
  team's addresses before the service can answer requests. Conversation
  persistence and associating saved history with a user remain deferred.
- Live source eligibility and retrieval quality depend on the existing Cloud
  knowledge state and the integrity-verified cache loaded for the Backend
  provider session. Cache age does not invalidate that snapshot; an operator
  refreshes deliberately after an approved library update. Source approval,
  publication states and schema are unchanged.
- A live request on 2026-12-22 successfully refreshed 44,421 eligible records
  and answered an Ayat al-Kursi request from the approved `arabic_moyassar`
  tafsir edition. A live Al-Saadi follow-up was assessed as insufficient. A
  later attempt to validate the revised tafsir candidate budget could not
  complete a forced Supabase refresh (`SupabaseImportError`) and Gemini returned
  `ConnectError` / HTTP 503. This is not evidence that the
  revised Al-Saadi path succeeds live.
- The Q014 diagnostic exercises the answer use case, local FTS retrieval and
  real Gemini adapter, but does not start FastAPI or Flutter. A successful
  Gemini response through HTTP and into the Flutter UI remains unverified.
- The earlier local acceptance note recorded the Q014 runner's removed
  five-minute age gate and predates the rerun above; its `cache_expired` result
  is obsolete. The verified cache fingerprint, record count and corpus hash
  were checked successfully by the revised runner before the reported Gemini
  connection failures.
