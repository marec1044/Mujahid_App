import {createHash, randomBytes} from "node:crypto";
import {initializeApp} from "firebase-admin/app";
import {getFirestore, Timestamp} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";

initializeApp();
export const db = getFirestore();
export const maxGroupMembers = 8;

export function uidOf(request: CallableRequest<unknown>): string {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Sign in is required.");
  return uid;
}

export function text(value: unknown, field: string, max: number): string {
  if (typeof value !== "string") {
    throw new HttpsError("invalid-argument", `${field} is required.`);
  }
  const normalized = value.trim();
  if (!normalized || normalized.length > max) {
    throw new HttpsError("invalid-argument", `${field} is invalid.`);
  }
  return normalized;
}

export function bool(value: unknown, field: string): boolean {
  if (typeof value !== "boolean") {
    throw new HttpsError("invalid-argument", `${field} must be true or false.`);
  }
  return value;
}

export function safeHandle(value: string): string {
  return value.toLowerCase().replace(/[^a-z0-9_]/g, "").slice(0, 24);
}

export function randomCode(length = 10): string {
  const alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
  const bytes = randomBytes(length);
  return Array.from(bytes, (byte) => alphabet[byte % alphabet.length]).join("");
}

export function hash(value: string): string {
  return createHash("sha256").update(value).digest("hex");
}

export function friendshipId(a: string, b: string): string {
  return [a, b].sort().join("__");
}

export async function requireActiveMember(groupId: string, uid: string) {
  const member = await db.doc(`fajrGroups/${groupId}/members/${uid}`).get();
  if (!member.exists || member.data()?.active !== true) {
    throw new HttpsError("permission-denied", "Active group membership is required.");
  }
  return member;
}

export async function requireManager(groupId: string, uid: string) {
  const member = await requireActiveMember(groupId, uid);
  if (!["owner", "admin"].includes(String(member.data()?.role))) {
    throw new HttpsError("permission-denied", "A group owner or admin is required.");
  }
  return member;
}

export async function assertNotBlocked(a: string, b: string): Promise<void> {
  const [ab, ba] = await Promise.all([
    db.doc(`userBlocks/${a}/blocked/${b}`).get(),
    db.doc(`userBlocks/${b}/blocked/${a}`).get(),
  ]);
  if (ab.exists || ba.exists) {
    throw new HttpsError("permission-denied", "This action is unavailable.");
  }
}

export async function rateLimit(
  uid: string,
  action: string,
  maxCount: number,
  windowMs: number,
): Promise<void> {
  const ref = db.doc(`rateLimits/${uid}/actions/${action}`);
  const now = Date.now();
  await db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(ref);
    const data = snapshot.data();
    const start = (data?.windowStartedAt as Timestamp | undefined)?.toMillis() ?? 0;
    const count = typeof data?.count === "number" ? data.count : 0;
    if (now - start < windowMs && count >= maxCount) {
      throw new HttpsError("resource-exhausted", "Please wait before trying again.");
    }
    const reset = now - start >= windowMs;
    transaction.set(ref, {
      windowStartedAt: Timestamp.fromMillis(reset ? now : start || now),
      count: reset ? 1 : count + 1,
      updatedAt: Timestamp.fromMillis(now),
    });
  });
}

export function timestamp(value: unknown, field: string): Timestamp {
  if (typeof value !== "number" || !Number.isFinite(value)) {
    throw new HttpsError("invalid-argument", `${field} must be a timestamp.`);
  }
  return Timestamp.fromMillis(value);
}
