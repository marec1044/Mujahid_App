# Fajr Companions backend

The Flutter app calculates the next 60 Fajr times on-device with the Egyptian General Authority of Survey method. It sends only UTC trigger times and the selected group to Firebase; it does not upload the coordinates. Re-save the schedule before the 60-day queue expires, and after changing location or device time zone. The Android/iOS local reminder is also scheduled on-device, so the personal alarm still works without internet. On Android, exact alarm access is requested only when the user enables this local reminder; if denied, Android uses an inexact schedule that may be delayed.

The Cloud Functions in `src/index.ts` create friend/group requests, enforce membership and consent, deliver FCM reminders, allow one opted-in retry after 10 minutes, close sessions after 45 minutes, and prune session history after 30 days. FCM's delivery acceptance is shown as “notification sent”; the app does not claim that an alert reached or woke a person. If no device token is registered, the state is “delivery failed.”

## Before enabling live reminders

1. Enable Firebase Authentication, Cloud Firestore, and Firebase Cloud Messaging for project `mujahid-d69ae`.
2. Install Firebase CLI and select the project with `firebase use mujahid-d69ae`.
3. Install the backend dependencies from this directory with `npm install`, then run `npm run build`.
4. Deploy the Firestore rules, indexes, and Functions from the project root with `firebase deploy --only firestore,functions`.
5. Scheduled Functions use Cloud Scheduler. Enable the Scheduler API and configure the project's billing plan before deployment. The scheduled delivery and cleanup jobs incur Firebase/Google Cloud usage charges.
6. For iOS, configure APNs in Firebase and the app signing capabilities before expecting push notifications on iPhones.

Firestore persistence keeps previously loaded groups and history available offline. Creating groups and changing schedules still need an internet connection. A response tapped on a local reminder is queued on the device and syncs when the app is online again, provided the 45-minute response window has not ended. Friend notifications require internet on the receiving phone and expire after 45 minutes.

Do not ship until the Functions are deployed, rules/indexes have finished building, Android and iOS push are exercised on real devices, and the Play Store privacy/Data Safety declarations are reviewed for account identifiers, notification tokens, and foreground-only location use.
