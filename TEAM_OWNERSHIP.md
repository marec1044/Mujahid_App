# Team ownership

Assignments follow the eight-person split described in the project plan. Names are left open for the team to fill in.

| Owner | Exclusive folders | Owns |
| --- | --- | --- |
| Mobile 1 | `features/prayer/presentation`, `features/quran/presentation`, `features/adhkar/presentation` | Prayer, Quran and remembrance screens |
| Mobile 2 | `features/journey/presentation`, `features/challenge/presentation`, `features/fajr_companions/presentation` | Personal journey, 30-day challenge and Fajr circle screens |
| Mobile 3 | `features/intelligent_reminders/presentation`, `features/smart_detection/presentation` | Notification UI and opt-in device feature UI |
| Backend 1 | `core/firebase`, `core/storage` | Firebase setup, auth and shared persistence conventions |
| Backend 2 | `features/good_deeds/data`, `features/quran/data`, `features/ai_assistant/data`, `features/fajr_companions/data` | Trusted content, opportunity and Fajr circle data integration |
| AI 1 | `features/ai_assistant/domain`, `features/ai_assistant/presentation` | RAG flows, source display and answer guardrails |
| AI 2 | `features/intelligent_reminders/domain`, `features/journey/domain` | Personalization signals and user-controlled insight rules |
| Maps + Security | `features/privacy`, `features/good_deeds/presentation` | Consent, data lifecycle, location UX and safety review, plus the daily misbaha screen |

## Coordination rules

1. Work only in your assigned layer folders and do not edit another teammate's assigned folders.
2. Coordinate changes to `domain` contracts with the teammate who owns that feature's `presentation` layer.
3. Do not import another feature's `data` or `presentation` files. Agree on a domain contract or move genuinely reusable code to `shared`.
4. Firebase calls stay behind repository implementations. Coordinate shared Firebase setup with Backend 1.
5. Keep personal journey data private by default. No public scores, rankings, audio recording, or retention of detected song lists.
6. Add your name beside your role when the team assigns people.
