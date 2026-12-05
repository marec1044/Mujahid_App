import {FieldValue, Timestamp} from "firebase-admin/firestore";
import {getMessaging} from "firebase-admin/messaging";
import {onSchedule} from "firebase-functions/v2/scheduler";
import {HttpsError, onCall} from "firebase-functions/v2/https";
import {
  assertNotBlocked,
  bool,
  db,
  friendshipId,
  hash,
  maxGroupMembers,
  randomCode,
  rateLimit,
  requireActiveMember,
  requireManager,
  safeHandle,
  text,
  timestamp,
  uidOf,
} from "./common";

const region = "europe-west1";

export const ensureFajrProfile = onCall({region}, async (request) => {
  const uid = uidOf(request);
  const authUser = await import("firebase-admin/auth").then((m) => m.getAuth().getUser(uid));
  const ref = db.doc(`users/${uid}`);
  const existing = await ref.get();
  if (existing.exists) return existing.data();
  const displayName = text(request.data.displayName ?? authUser.displayName ?? "مستخدم مجاهد", "displayName", 64);
  const base = safeHandle(displayName.normalize("NFKD").replace(/[^a-zA-Z0-9_]/g, "")) || `fajr${uid.slice(0, 8)}`;
  let username = base;
  for (let i = 0; i < 6; i++) {
    const candidate = i === 0 ? base : `${base}${uid.slice(i, i + 4)}`.slice(0, 24);
    const nameRef = db.doc(`usernames/${candidate}`);
    const outcome = await db.runTransaction(async (tx) => {
      const [profile, reserved] = await Promise.all([tx.get(ref), tx.get(nameRef)]);
      if (profile.exists) return {done: true, data: profile.data()};
      if (reserved.exists) return {done: false};
      const profileData = {uid, username: candidate, displayName, photoUrl: request.data.photoUrl ?? null, createdAt: FieldValue.serverTimestamp(), updatedAt: FieldValue.serverTimestamp()};
      tx.create(nameRef, {uid, createdAt: FieldValue.serverTimestamp()});
      tx.create(ref, profileData);
      return {done: true, data: profileData};
    });
    if (outcome.done) return {username: outcome.data?.username ?? username, displayName: outcome.data?.displayName ?? displayName, photoUrl: outcome.data?.photoUrl ?? null};
    username = candidate;
  }
  throw new HttpsError("resource-exhausted", "Could not reserve a username.");
});

export const sendFajrFriendRequest = onCall({region}, async (request) => {
  const uid = uidOf(request); await rateLimit(uid, "friend-request", 20, 60 * 60 * 1000);
  const username = text(request.data.username, "username", 24).toLowerCase();
  const target = await db.doc(`usernames/${username}`).get();
  if (!target.exists) throw new HttpsError("not-found", "Account not found.");
  const toUid = String(target.data()?.uid ?? "");
  if (!toUid || toUid === uid) throw new HttpsError("invalid-argument", "Invalid friend.");
  await assertNotBlocked(uid, toUid);
  const pair = friendshipId(uid, toUid);
  const friendship = db.doc(`friendships/${pair}`);
  if ((await friendship.get()).exists) throw new HttpsError("already-exists", "Already friends.");
  const reqId = hash(`${uid}__${toUid}`);
  const req = db.doc(`friendRequests/${reqId}`);
  const existing = await req.get();
  if (existing.exists && existing.data()?.status === "pending") return {requestId: reqId};
  await req.set({fromUid: uid, toUid, status: "pending", createdAt: FieldValue.serverTimestamp()});
  return {requestId: reqId};
});

export const respondToFajrFriendRequest = onCall({region}, async (request) => {
  const uid = uidOf(request), requestId = text(request.data.requestId, "requestId", 160), accept = bool(request.data.accept, "accept");
  const ref = db.doc(`friendRequests/${requestId}`);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref); const d = snap.data();
    if (!snap.exists || d?.toUid !== uid || d.status !== "pending") throw new HttpsError("failed-precondition", "Request is no longer pending.");
    tx.update(ref, {status: accept ? "accepted" : "declined", respondedAt: FieldValue.serverTimestamp()});
    if (accept) tx.create(db.doc(`friendships/${friendshipId(uid, String(d.fromUid))}`), {memberUids: [uid, d.fromUid], createdAt: FieldValue.serverTimestamp()});
  }); return {};
});

export const removeFajrFriend = onCall({region}, async (r) => { const uid = uidOf(r), friend = text(r.data.friendUid, "friendUid", 128); await db.doc(`friendships/${friendshipId(uid, friend)}`).delete(); return {}; });
export const blockFajrUser = onCall({region}, async (r) => { const uid = uidOf(r), target = text(r.data.userUid, "userUid", 128); if (uid === target) throw new HttpsError("invalid-argument", "Cannot block yourself."); await db.doc(`userBlocks/${uid}/blocked/${target}`).set({createdAt: FieldValue.serverTimestamp()}); await db.doc(`friendships/${friendshipId(uid, target)}`).delete(); return {}; });

export const createFajrGroup = onCall({region}, async (r) => {
  const uid = uidOf(r); await rateLimit(uid, "create-group", 5, 86400000);
  const name = text(r.data.name, "name", 48), description = typeof r.data.description === "string" ? r.data.description.slice(0, 180) : "";
  const profile = await db.doc(`users/${uid}`).get(); if (!profile.exists) throw new HttpsError("failed-precondition", "Create a profile first.");
  const ref = db.collection("fajrGroups").doc();
  const member = profile.data()!;
  await db.runTransaction(async (tx) => {
    tx.create(ref, {name, description, ownerUid: uid, memberUids: [uid], memberCount: 1, settings: {allowInvites: true, allowMemberInvites: false, shareResponses: true}, createdAt: FieldValue.serverTimestamp(), updatedAt: FieldValue.serverTimestamp()});
    tx.create(ref.collection("members").doc(uid), {uid, displayName: member.displayName, username: member.username, role: "owner", active: true, consentToAlerts: false, consentToStatusSharing: false, consentToRetries: false, joinedAt: FieldValue.serverTimestamp()});
  }); return {groupId: ref.id};
});

export const inviteFriendToFajrGroup = onCall({region}, async (r) => {
  const uid = uidOf(r), groupId = text(r.data.groupId, "groupId", 128), friendUid = text(r.data.friendUid, "friendUid", 128);
  await rateLimit(uid, "group-invite", 30, 60 * 60 * 1000);
  const actor = await requireActiveMember(groupId, uid); const group = await db.doc(`fajrGroups/${groupId}`).get();
  if (group.data()?.settings?.allowInvites === false) throw new HttpsError("permission-denied", "Invites are disabled.");
  if (actor.data()?.role !== "owner" && actor.data()?.role !== "admin" && group.data()?.settings?.allowMemberInvites !== true) throw new HttpsError("permission-denied", "Invites are disabled.");
  await assertNotBlocked(uid, friendUid);
  const f = await db.doc(`friendships/${friendshipId(uid, friendUid)}`).get(); if (!f.exists) throw new HttpsError("permission-denied", "Invite friends only.");
  const m = await db.doc(`fajrGroups/${groupId}/members/${friendUid}`).get(); if (m.exists && m.data()?.active) throw new HttpsError("already-exists", "Already a member.");
  const ref = db.collection("groupInvitations").doc(); await ref.set({groupId, groupName: group.data()?.name, fromUid: uid, toUid: friendUid, status: "pending", createdAt: FieldValue.serverTimestamp()}); return {invitationId: ref.id};
});

export const createFajrGroupInviteCode = onCall({region}, async (r) => {
  const uid = uidOf(r), groupId = text(r.data.groupId, "groupId", 128); await rateLimit(uid, "invite-code", 10, 86400000); await requireManager(groupId, uid);
  const code = randomCode(10), ref = db.doc(`fajrInviteCodes/${hash(code)}`); const expiresAt = Timestamp.fromMillis(Date.now() + 7 * 86400000);
  await ref.set({groupId, createdBy: uid, expiresAt, createdAt: FieldValue.serverTimestamp(), active: true}); return {code, expiresAt: expiresAt.toMillis()};
});

export const requestToJoinFajrGroup = onCall({region}, async (r) => {
  const uid = uidOf(r), code = text(r.data.code, "code", 16).toUpperCase(); await rateLimit(uid, "join-code", 10, 60 * 60 * 1000); const codeRef = db.doc(`fajrInviteCodes/${hash(code)}`), codeSnap = await codeRef.get();
  if (!codeSnap.exists || codeSnap.data()?.active !== true || (codeSnap.data()?.expiresAt as Timestamp).toMillis() < Date.now()) throw new HttpsError("not-found", "Invite code is invalid or expired.");
  const groupId = String(codeSnap.data()?.groupId), groupRef = db.doc(`fajrGroups/${groupId}`);
  const inviteRef = db.collection("groupInvitations").doc(`${groupId}_${uid}`);
  await db.runTransaction(async (tx) => {
    const [g, member, p, invite] = await Promise.all([tx.get(groupRef), tx.get(groupRef.collection("members").doc(uid)), tx.get(db.doc(`users/${uid}`)), tx.get(inviteRef)]);
    if (!g.exists || !p.exists) throw new HttpsError("not-found", "Group or profile not found.");
    if (member.exists && member.data()?.active) throw new HttpsError("already-exists", "Already a member.");
    const data = g.data()!; if (Number(data.memberCount) >= maxGroupMembers) throw new HttpsError("resource-exhausted", "Group is full.");
    if (data.settings?.allowInvites === false) throw new HttpsError("permission-denied", "Invites are disabled.");
    if (invite.exists && invite.data()?.status === "pending") return;
    tx.set(inviteRef, {groupId, groupName: data.name, fromUid: uid, toUid: data.ownerUid, applicantUid: uid, status: "joinRequest", createdAt: FieldValue.serverTimestamp()});
  }); return {groupId, requested: true};
});

export const respondToFajrGroupInvitation = onCall({region}, async (r) => {
  const uid = uidOf(r), invitationId = text(r.data.invitationId, "invitationId", 160), accept = bool(r.data.accept, "accept"), ref = db.doc(`groupInvitations/${invitationId}`);
  await db.runTransaction(async (tx) => {
    const inv = await tx.get(ref), d = inv.data();
    if (!inv.exists || d?.status !== "pending" && d?.status !== "joinRequest") throw new HttpsError("failed-precondition", "Invitation is no longer pending.");
    const groupId = String(d.groupId), groupRef = db.doc(`fajrGroups/${groupId}`), group = await tx.get(groupRef);
    const targetUid = d.status === "joinRequest" ? String(d.applicantUid) : String(d.toUid);
    if (d.status === "pending" && d.toUid !== uid) throw new HttpsError("permission-denied", "This invitation is for another user.");
    if (d.status === "joinRequest" && ![group.data()?.ownerUid].includes(uid)) throw new HttpsError("permission-denied", "Only the group owner can approve join requests.");
    if (!accept) { tx.update(ref, {status: "declined", respondedAt: FieldValue.serverTimestamp()}); return; }
    const memberRef = groupRef.collection("members").doc(targetUid), member = await tx.get(memberRef);
    const wasActive = member.data()?.active === true;
    if (!wasActive && Number(group.data()?.memberCount ?? 0) >= maxGroupMembers) throw new HttpsError("resource-exhausted", "Group is full.");
    const profile = await tx.get(db.doc(`users/${targetUid}`)); if (!profile.exists) throw new HttpsError("not-found", "User profile not found.");
    tx.set(memberRef, {uid: targetUid, displayName: profile.data()?.displayName, username: profile.data()?.username, role: "member", active: true, consentToAlerts: false, consentToStatusSharing: false, consentToRetries: false, joinedAt: FieldValue.serverTimestamp()});
    tx.update(groupRef, {memberUids: FieldValue.arrayUnion(targetUid), memberCount: FieldValue.increment(wasActive ? 0 : 1), updatedAt: FieldValue.serverTimestamp()});
    tx.update(ref, {status: "accepted", respondedAt: FieldValue.serverTimestamp()});
  }); return {};
});

export const updateFajrGroupConsent = onCall({region}, async (r) => {
  const uid = uidOf(r), groupId = text(r.data.groupId, "groupId", 128), alerts = bool(r.data.consentToAlerts, "consentToAlerts"), share = bool(r.data.consentToStatusSharing, "consentToStatusSharing"), retries = bool(r.data.consentToRetries, "consentToRetries");
  await requireActiveMember(groupId, uid); await db.doc(`fajrGroups/${groupId}/members/${uid}`).update({consentToAlerts: alerts, consentToStatusSharing: share, consentToRetries: retries, consentUpdatedAt: FieldValue.serverTimestamp()});
  if (!alerts) await db.collection("fajrTriggers").where("groupId", "==", groupId).where("targetUid", "==", uid).where("status", "==", "pending").get().then((s) => Promise.all(s.docs.map((d) => d.ref.update({status: "cancelled", cancelledAt: FieldValue.serverTimestamp()})))); return {};
});

export const updateFajrGroupSettings = onCall({region}, async (r) => {
  const uid = uidOf(r), groupId = text(r.data.groupId, "groupId", 128), settings = r.data.settings;
  await requireManager(groupId, uid); if (typeof settings !== "object" || !settings) throw new HttpsError("invalid-argument", "settings is required.");
  const allowed = ["allowInvites", "allowMemberInvites", "shareResponses"];
  const clean: Record<string, boolean> = {}; for (const key of allowed) if (key in settings) clean[key] = bool(settings[key], key);
  await db.doc(`fajrGroups/${groupId}`).update({settings: clean, updatedAt: FieldValue.serverTimestamp()}); return {};
});

export const leaveFajrGroup = onCall({region}, async (r) => {
  const uid = uidOf(r), groupId = text(r.data.groupId, "groupId", 128), groupRef = db.doc(`fajrGroups/${groupId}`), memberRef = groupRef.collection("members").doc(uid);
  await db.runTransaction(async (tx) => { const [g, m] = await Promise.all([tx.get(groupRef), tx.get(memberRef)]); if (!m.exists || m.data()?.active !== true) return; if (m.data()?.role === "owner" && Number(g.data()?.memberCount) > 1) throw new HttpsError("failed-precondition", "Transfer ownership before leaving."); tx.update(memberRef, {active: false, consentToAlerts: false, consentToStatusSharing: false, consentToRetries: false, leftAt: FieldValue.serverTimestamp()}); tx.update(groupRef, {memberUids: FieldValue.arrayRemove(uid), memberCount: FieldValue.increment(-1), updatedAt: FieldValue.serverTimestamp()}); });
  const triggers = await db.collection("fajrTriggers").where("groupId", "==", groupId).where("targetUid", "==", uid).where("status", "==", "pending").get(); await Promise.all(triggers.docs.map((d) => d.ref.update({status: "cancelled"})));
  const scheduleId = `${uid}_${groupId}`; await db.doc(`fajrSchedules/${scheduleId}`).set({enabled: false, updatedAt: FieldValue.serverTimestamp()}, {merge: true});
  const [owned, local] = await Promise.all([
    db.collection("fajrTriggers").where("scheduleId", "==", scheduleId).where("status", "==", "pending").get(),
    db.collection("fajrLocalTriggers").where("scheduleId", "==", scheduleId).where("status", "==", "pending").get(),
  ]);
  await Promise.all([...owned.docs, ...local.docs].map((d) => d.ref.update({status: "cancelled"}))); return {};
});

export const removeFajrGroupMember = onCall({region}, async (r) => {
  const uid = uidOf(r), groupId = text(r.data.groupId, "groupId", 128), target = text(r.data.memberUid, "memberUid", 128); await requireManager(groupId, uid);
  const groupRef = db.doc(`fajrGroups/${groupId}`), memberRef = groupRef.collection("members").doc(target);
  await db.runTransaction(async (tx) => { const [g, m] = await Promise.all([tx.get(groupRef), tx.get(memberRef)]); if (!m.exists || m.data()?.active !== true) return; if (m.data()?.role === "owner") throw new HttpsError("failed-precondition", "The owner cannot be removed."); tx.update(memberRef, {active: false, consentToAlerts: false, consentToStatusSharing: false, consentToRetries: false, removedAt: FieldValue.serverTimestamp()}); tx.update(groupRef, {memberUids: FieldValue.arrayRemove(target), memberCount: FieldValue.increment(-1)}); });
  const pending = await db.collection("fajrTriggers").where("groupId", "==", groupId).where("targetUid", "==", target).where("status", "==", "pending").get(); await Promise.all(pending.docs.map((d) => d.ref.update({status: "cancelled"})));
  const scheduleId = `${target}_${groupId}`; await db.doc(`fajrSchedules/${scheduleId}`).set({enabled: false, updatedAt: FieldValue.serverTimestamp()}, {merge: true});
  const [owned, local] = await Promise.all([
    db.collection("fajrTriggers").where("scheduleId", "==", scheduleId).where("status", "==", "pending").get(),
    db.collection("fajrLocalTriggers").where("scheduleId", "==", scheduleId).where("status", "==", "pending").get(),
  ]);
  await Promise.all([...owned.docs, ...local.docs].map((d) => d.ref.update({status: "cancelled"}))); return {};
});

export const saveFajrSchedule = onCall({region}, async (r) => {
  const uid = uidOf(r), groupId = text(r.data.groupId, "groupId", 128); await rateLimit(uid, "save-schedule", 20, 60 * 60 * 1000); await requireActiveMember(groupId, uid);
  const offset = Number(r.data.offsetMinutes), retryCount = Number(r.data.retryCount), retryEvery = Number(r.data.retryIntervalMinutes), windowMinutes = Number(r.data.sessionWindowMinutes);
  const days = r.data.repeatDays; const instants = r.data.upcomingTriggers;
  if (!Number.isInteger(offset) || offset < -60 || offset > 60 || !Array.isArray(days) || days.some((d) => !Number.isInteger(d) || d < 1 || d > 7) || !Array.isArray(instants) || instants.length > 60 || ![0, 1].includes(retryCount) || retryEvery !== 10 || windowMinutes !== 45 || r.data.calculationMethod !== "egyptian") throw new HttpsError("invalid-argument", "Schedule settings are invalid.");
  const enabled = bool(r.data.enabled, "enabled"), localNotificationEnabled = bool(r.data.localNotificationEnabled, "localNotificationEnabled");
  const profile = await db.doc(`users/${uid}`).get(), timeZone = text(r.data.timeZone, "timeZone", 64); const ref = db.collection("fajrSchedules").doc(`${uid}_${groupId}`);
  await db.runTransaction(async (tx) => {
    const [member, group] = await Promise.all([tx.get(db.doc(`fajrGroups/${groupId}/members/${uid}`)), tx.get(db.doc(`fajrGroups/${groupId}`))]);
    if (member.data()?.active !== true || !group.exists) throw new HttpsError("failed-precondition", "Active group membership is required.");
    tx.set(ref, {ownerUid: uid, groupId, enabled, localNotificationEnabled: enabled && localNotificationEnabled, offsetMinutes: offset, repeatDays: [...new Set(days as number[])], timeZone, calculationMethod: "egyptian", retryCount, retryIntervalMinutes: 10, sessionWindowMinutes: 45, updatedAt: FieldValue.serverTimestamp(), nextTriggerAt: instants.length ? timestamp(instants[0], "trigger") : null});
  });
  const batch = db.batch();
  const [old, oldLocal] = await Promise.all([
    db.collection("fajrTriggers").where("scheduleId", "==", ref.id).where("status", "==", "pending").get(),
    db.collection("fajrLocalTriggers").where("scheduleId", "==", ref.id).where("status", "==", "pending").get(),
  ]);
  old.docs.forEach((d) => batch.update(d.ref, {status: "cancelled"}));
  oldLocal.docs.forEach((d) => batch.update(d.ref, {status: "cancelled"}));
  if (enabled) for (const value of instants) {
    const at = timestamp(value, "trigger");
    if (at.toMillis() < Date.now() + 30000 || at.toMillis() > Date.now() + 65 * 86400000) continue;
    const minute = Math.floor(at.toMillis() / 60000);
    const trigger = db.collection("fajrTriggers").doc();
    batch.create(trigger, {scheduleId: ref.id, groupId, ownerUid: uid, ownerLocalNotification: localNotificationEnabled, createdBy: uid, createdByName: profile.data()?.displayName ?? "عضو", scheduledAt: at, status: "pending", attempt: 0, retryCount, retryIntervalMinutes: 10, sessionWindowMinutes: 45, createdAt: FieldValue.serverTimestamp()});
    if (localNotificationEnabled) {
      const localRef = db.doc(`fajrLocalTriggers/${uid}_${groupId}_${minute}`);
      batch.set(localRef, {uid, groupId, scheduleId: ref.id, sessionId: `fajr_${groupId}_${minute}`, scheduledAt: at, expiresAt: Timestamp.fromMillis(at.toMillis() + 45 * 60000), status: "pending", createdAt: FieldValue.serverTimestamp()});
    }
  }
  await batch.commit(); return {};
});

export const respondToFajrSession = onCall({region}, async (r) => {
  const uid = uidOf(r), sessionId = text(r.data.sessionId, "sessionId", 128), response = text(r.data.response, "response", 32);
  if (!["reminderOpened", "confirmedAwake", "requestedReminder", "notParticipating"].includes(response)) throw new HttpsError("invalid-argument", "Unsupported response.");
  const sessionRef = db.doc(`fajrSessions/${sessionId}`), session = await sessionRef.get(); if (!session.exists) throw new HttpsError("not-found", "Session not found.");
  const groupId = String(session.data()?.groupId); await requireActiveMember(groupId, uid);
  if (session.data()?.status !== "active" || (session.data()?.expiresAt as Timestamp).toMillis() <= Date.now()) throw new HttpsError("failed-precondition", "The response window has ended.");
  if (response === "requestedReminder" && (session.data()?.expiresAt as Timestamp).toMillis() < Date.now() + 10 * 60000) throw new HttpsError("failed-precondition", "There is not enough time left for another reminder.");
  const member = await db.doc(`fajrGroups/${groupId}/members/${uid}`).get();
  const minute = sessionId.split("_").at(-1);
  const localTrigger = minute ? await db.doc(`fajrLocalTriggers/${uid}_${groupId}_${minute}`).get() : null;
  const hasLocalReminder = localTrigger?.exists === true && ["pending", "triggered"].includes(String(localTrigger.data()?.status));
  if (member.data()?.consentToAlerts !== true && !hasLocalReminder) throw new HttpsError("failed-precondition", "Enable alerts consent first.");
  await sessionRef.collection("responses").doc(uid).set({uid, groupId, displayName: member.data()?.displayName ?? "عضو", responseStatus: response, updatedAt: FieldValue.serverTimestamp(), respondedAt: FieldValue.serverTimestamp()}, {merge: true});
  if (response === "requestedReminder") { const trigger = db.collection("fajrTriggers").doc(); await trigger.set({scheduleId: null, sessionId, groupId, targetUid: uid, targetName: member.data()?.displayName ?? "عضو", scheduledAt: Timestamp.fromMillis(Date.now() + 10 * 60000), status: "pending", attempt: 1, retryCount: 0, sessionWindowMinutes: 45, createdAt: FieldValue.serverTimestamp()}); }
  return {};
});

export const markFajrSessionOpened = onCall({region}, async (r) => { const uid = uidOf(r), sessionId = text(r.data.sessionId, "sessionId", 128); const session = await db.doc(`fajrSessions/${sessionId}`).get(); if (!session.exists) throw new HttpsError("not-found", "Session not found."); const groupId = String(session.data()?.groupId); await requireActiveMember(groupId, uid); await db.doc(`fajrSessions/${sessionId}/responses/${uid}`).set({uid, groupId, responseStatus: "reminderOpened", updatedAt: FieldValue.serverTimestamp()}, {merge: true}); return {}; });

export const sendFajrTestReminder = onCall({region}, async (r) => {
  const uid = uidOf(r), groupId = text(r.data.groupId, "groupId", 128); await rateLimit(uid, "test-reminder", 3, 86400000); await requireActiveMember(groupId, uid);
  const member = await db.doc(`fajrGroups/${groupId}/members/${uid}`).get(); if (member.data()?.consentToAlerts !== true) throw new HttpsError("failed-precondition", "Enable alerts consent first.");
  const user = await db.doc(`users/${uid}`).get(); const tokens = await db.doc(`users/${uid}/devices`).collection("tokens").get(); const values = tokens.docs.map((d) => d.data().token).filter((x): x is string => typeof x === "string");
  if (values.length) await getMessaging().sendEachForMulticast({tokens: values, notification: {title: "تجربة تنبيه صحبة الفجر", body: "هذا تنبيه تجريبي لك وحدك، ولم يصل لأعضاء المجموعة."}, data: {type: "fajr_test"}});
  return {sent: values.length > 0, username: user.data()?.username ?? ""};
});

export const processFajrTriggers = onSchedule({region, schedule: "every 1 minutes", timeZone: "Africa/Cairo", timeoutSeconds: 60, memory: "256MiB"}, async () => {
  const now = Timestamp.now(), due = await db.collection("fajrTriggers").where("status", "==", "pending").where("scheduledAt", "<=", now).limit(100).get();
  for (const trigger of due.docs) {
    const d = trigger.data();
    try {
      if (!d.sessionId && (d.scheduledAt as Timestamp).toMillis() + Number(d.sessionWindowMinutes ?? 45) * 60000 <= Date.now()) {
        await trigger.ref.update({status: "expired", processedAt: FieldValue.serverTimestamp()});
        continue;
      }
      const groupId = String(d.groupId), group = await db.doc(`fajrGroups/${groupId}`).get();
      const recipients: Array<{uid: string; name: string}> = [];
      if (d.targetUid) recipients.push({uid: String(d.targetUid), name: String(d.targetName ?? "عضو")});
      else if (group.exists) {
        const members = await group.ref.collection("members").where("active", "==", true).get();
        for (const m of members.docs) if (m.data().consentToAlerts === true) recipients.push({uid: m.id, name: String(m.data().displayName ?? "عضو")});
      }
      const minute = Math.floor((d.scheduledAt as Timestamp).toMillis() / 60000);
      const sessionRef = d.sessionId ? db.doc(`fajrSessions/${d.sessionId}`) : db.doc(`fajrSessions/fajr_${groupId}_${minute}`);
      if (!d.sessionId) {
        await db.runTransaction(async (transaction) => {
          const existing = await transaction.get(sessionRef);
          if (!existing.exists) transaction.create(sessionRef, {groupId, sourceUid: d.ownerUid, sourceLocalNotification: d.ownerLocalNotification === true, sourceName: d.createdByName ?? "صحبة الفجر", scheduledAt: d.scheduledAt, startedAt: now, expiresAt: Timestamp.fromMillis((d.scheduledAt as Timestamp).toMillis() + Number(d.sessionWindowMinutes ?? 45) * 60000), status: "active", createdAt: FieldValue.serverTimestamp()});
        });
      }
      const session = await sessionRef.get();
      if (d.sessionId && (!session.exists || session.data()?.status !== "active")) {
        await trigger.ref.update({status: "expired", processedAt: FieldValue.serverTimestamp()});
        continue;
      }
      for (const recipient of recipients) {
        const member = await db.doc(`fajrGroups/${groupId}/members/${recipient.uid}`).get(); if (member.data()?.active !== true) continue;
        const responseRef = sessionRef.collection("responses").doc(recipient.uid);
        if (!d.targetUid) {
          const minute = Math.floor((d.scheduledAt as Timestamp).toMillis() / 60000);
          const localRef = db.doc(`fajrLocalTriggers/${recipient.uid}_${groupId}_${minute}`);
          let hasLocalReminder = false;
          await db.runTransaction(async (transaction) => {
            const [local, prior] = await Promise.all([transaction.get(localRef), transaction.get(responseRef)]);
            if (local.data()?.status !== "pending" || prior.exists) return;
            transaction.update(localRef, {status: "triggered", processedAt: FieldValue.serverTimestamp()});
            transaction.set(responseRef, {uid: recipient.uid, groupId, displayName: recipient.name, responseStatus: "notificationSent", deliveryStatus: "localScheduled", attemptCount: 0, lastAttemptAt: FieldValue.serverTimestamp(), updatedAt: FieldValue.serverTimestamp()}, {merge: true});
            hasLocalReminder = true;
          });
          if (hasLocalReminder) continue;
        }
        if (member.data()?.consentToAlerts !== true) continue;
        let shouldSend = false;
        await db.runTransaction(async (transaction) => {
          const prior = await transaction.get(responseRef);
          const status = String(prior.data()?.responseStatus ?? "");
          if (Number(d.attempt ?? 0) === 0 && prior.exists) return;
          if (["confirmedAwake", "requestedReminder", "notParticipating"].includes(status)) return;
          if (Number(d.attempt ?? 0) === 1 && Number(prior.data()?.attemptCount ?? 0) >= 2) return;
          transaction.set(responseRef, {uid: recipient.uid, groupId, displayName: recipient.name, responseStatus: "notificationSent", deliveryStatus: "sending", attemptCount: Number(d.attempt ?? 0) + 1, lastAttemptAt: FieldValue.serverTimestamp(), updatedAt: FieldValue.serverTimestamp()}, {merge: true});
          shouldSend = true;
        });
        if (!shouldSend) continue;
        const tokenSnap = await db.collection(`users/${recipient.uid}/devices`).get(); const tokens = tokenSnap.docs.map((x) => x.data().token).filter((x): x is string => typeof x === "string");
        if (!tokens.length) {
          await responseRef.set({uid: recipient.uid, groupId, displayName: recipient.name, responseStatus: "deliveryFailed", deliveryStatus: "noRegisteredDevice", attemptCount: Number(d.attempt ?? 0) + 1, lastAttemptAt: FieldValue.serverTimestamp(), updatedAt: FieldValue.serverTimestamp()}, {merge: true});
          continue;
        }
        let accepted = false;
        try {
          const expiryMillis = (session.data()?.expiresAt as Timestamp | undefined)?.toMillis() ?? Date.now() + 45 * 60000;
          const result = await getMessaging().sendEachForMulticast({tokens, notification: {title: "صحبة الفجر", body: `${d.createdByName ?? "أحد أصحابك"} يذكّركم بالفجر. اضغط لتأكيد حالتك.`}, data: {type: "fajr_session", sessionId: sessionRef.id, groupId, expiresAt: String(expiryMillis)}, android: {ttl: Math.max(0, expiryMillis - Date.now())}, apns: {headers: {"apns-expiration": String(Math.floor(expiryMillis / 1000))}}});
          accepted = result.successCount > 0;
          result.responses.forEach((response, index) => { if (!response.success && response.error?.code === "messaging/registration-token-not-registered") void tokenSnap.docs[index]?.ref.delete(); });
        } catch (error) {
          await responseRef.update({responseStatus: "deliveryFailed", deliveryStatus: "providerError", updatedAt: FieldValue.serverTimestamp()});
          console.error("FCM delivery failed", sessionRef.id, recipient.uid, error);
          continue;
        }
        await responseRef.set({uid: recipient.uid, groupId, displayName: recipient.name, responseStatus: accepted ? "notificationSent" : "deliveryFailed", deliveryStatus: accepted ? "accepted" : "rejected", attemptCount: Number(d.attempt ?? 0) + 1, lastAttemptAt: FieldValue.serverTimestamp(), updatedAt: FieldValue.serverTimestamp()}, {merge: true});
        if (accepted && !d.targetUid && Number(d.attempt ?? 0) === 0 && Number(d.retryCount ?? 0) === 1 && member.data()?.consentToRetries === true) {
          const retry = db.collection("fajrTriggers").doc();
          await retry.set({scheduleId: d.scheduleId ?? null, sessionId: sessionRef.id, groupId, targetUid: recipient.uid, targetName: recipient.name, scheduledAt: Timestamp.fromMillis(Date.now() + 10 * 60000), status: "pending", attempt: 1, retryCount: 0, sessionWindowMinutes: Number(d.sessionWindowMinutes ?? 45), createdAt: FieldValue.serverTimestamp()});
        }
      }
      await trigger.ref.update({status: "sent", processedAt: FieldValue.serverTimestamp(), sessionId: sessionRef.id});
    } catch (error) { console.error("Fajr trigger failed", trigger.id, error); await trigger.ref.update({status: "failed", processedAt: FieldValue.serverTimestamp()}); }
  }
  const expired = await db.collection("fajrSessions").where("status", "==", "active").where("expiresAt", "<=", now).limit(100).get();
  for (const session of expired.docs) { await session.ref.update({status: "closed", closedAt: FieldValue.serverTimestamp()}); const responses = await session.ref.collection("responses").where("responseStatus", "in", ["notificationSent", "reminderOpened"]).get(); const batch = db.batch(); responses.docs.forEach((doc) => batch.update(doc.ref, {responseStatus: "noResponse", updatedAt: FieldValue.serverTimestamp()})); if (responses.size) await batch.commit(); }
});

export const pruneFajrHistory = onSchedule({region, schedule: "every day 03:20", timeZone: "Africa/Cairo", timeoutSeconds: 120}, async () => {
  const cutoff = Timestamp.fromMillis(Date.now() - 30 * 86400000); const old = await db.collection("fajrSessions").where("createdAt", "<", cutoff).limit(300).get();
  const writer = db.bulkWriter();
  for (const session of old.docs) {
    const responses = await session.ref.collection("responses").get();
    responses.docs.forEach((response) => writer.delete(response.ref));
    writer.delete(session.ref);
  }
  const localTriggers = await db.collection("fajrLocalTriggers").where("expiresAt", "<=", Timestamp.now()).limit(300).get();
  localTriggers.docs.forEach((trigger) => writer.delete(trigger.ref));
  await writer.close();
});
