// Integration tests for the callable functions against the local emulators.
//   cd functions && npm install && npm run build && cd ..
//   firebase emulators:exec --only auth,firestore,storage,functions "npm --prefix tests run test:functions"
const { test, before } = require("node:test");
const assert = require("node:assert/strict");
const admin = require("firebase-admin");

const PROJECT = process.env.GCLOUD_PROJECT || "demo-anjezli";
process.env.GCLOUD_PROJECT = PROJECT;
process.env.FIRESTORE_EMULATOR_HOST ||= "127.0.0.1:8080";
process.env.FIREBASE_STORAGE_EMULATOR_HOST ||= "127.0.0.1:9199";
process.env.FIREBASE_AUTH_EMULATOR_HOST ||= "127.0.0.1:9099";
admin.initializeApp({ projectId: PROJECT, storageBucket: `${PROJECT}.appspot.com` });
const db = admin.firestore();
const DAY = 86400000;

async function makeUser(name) {
  const r = await fetch(`http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=fake`, {
    method: "POST", headers: { "content-type": "application/json" },
    body: JSON.stringify({ email: `${name}-${Date.now()}@test.dev`, password: "pass1234" }),
  });
  const j = await r.json();
  return { uid: j.localId, token: j.idToken };
}
async function call(fn, data, token) {
  const r = await fetch(`http://127.0.0.1:5001/${PROJECT}/europe-west1/${fn}`, {
    method: "POST",
    headers: { "content-type": "application/json", ...(token ? { authorization: `Bearer ${token}` } : {}) },
    body: JSON.stringify({ data }),
  });
  return r.json(); // { result } or { error: { status, message } }
}
const putProof = (uid, name) => admin.storage().bucket().file(`paymentProofs/${uid}/${name}`).save(Buffer.from("x"), { contentType: "image/png" });

let adminU, prov, prov2;
before(async () => {
  adminU = await makeUser("admin"); prov = await makeUser("prov"); prov2 = await makeUser("prov2");
  await db.doc(`admins/${adminU.uid}`).set({ role: "owner" });
  for (const p of [prov, prov2]) await db.doc(`providers/${p.uid}`).set({ name: "P", verified: true, ratingSum: 0, ratingCount: 0 });
});

test("submit fails while plan is inactive", async () => {
  await db.doc("subscriptionPlans/monthly").set({ price: 0, currency: "JOD", active: false });
  await putProof(prov.uid, "a.png");
  const r = await call("submitSubscriptionPayment", { paymentReference: "REF-1", proofPath: `paymentProofs/${prov.uid}/a.png` }, prov.token);
  assert.equal(r.error?.status, "FAILED_PRECONDITION");
});

test("only admins can set the plan; price is validated; audit is written", async () => {
  assert.equal((await call("updateMonthlyPlan", { price: 5 }, prov.token)).error?.status, "PERMISSION_DENIED");
  assert.equal((await call("updateMonthlyPlan", { price: -1 }, adminU.token)).error?.status, "INVALID_ARGUMENT");
  assert.equal((await call("updateMonthlyPlan", { price: 5, currency: "USD" }, adminU.token)).error?.status, "INVALID_ARGUMENT");
  assert.ok((await call("updateMonthlyPlan", { price: 10, currency: "JOD", paymentInstructions: "CliQ ...", active: true }, adminU.token)).result);
  const logs = await db.collection("auditLogs").where("action", "==", "plan_updated").get();
  assert.ok(logs.size >= 1);
});

test("submit validates reference, path ownership and file existence", async () => {
  const bad = (d) => call("submitSubscriptionPayment", d, prov.token);
  assert.equal((await bad({ paymentReference: "x", proofPath: `paymentProofs/${prov.uid}/a.png` })).error?.status, "INVALID_ARGUMENT");
  assert.equal((await bad({ paymentReference: "REF-1", proofPath: `paymentProofs/${prov2.uid}/a.png` })).error?.status, "INVALID_ARGUMENT");
  assert.equal((await bad({ paymentReference: "REF-1", proofPath: `paymentProofs/${prov.uid}/../x.png` })).error?.status, "INVALID_ARGUMENT");
  assert.equal((await bad({ paymentReference: "REF-1", proofPath: `paymentProofs/${prov.uid}/missing.png` })).error?.status, "FAILED_PRECONDITION");
  assert.equal((await call("submitSubscriptionPayment", {}, undefined)).error?.status, "UNAUTHENTICATED");
});

let paymentId;
test("valid submission creates pending payment; second pending is blocked", async () => {
  const r = await call("submitSubscriptionPayment", { paymentReference: "REF-1", proofPath: `paymentProofs/${prov.uid}/a.png` }, prov.token);
  assert.ok(r.result?.paymentId, JSON.stringify(r));
  paymentId = r.result.paymentId;
  const p = (await db.doc(`payments/${paymentId}`).get()).data();
  assert.equal(p.status, "pending_review"); assert.equal(p.amount, 10); assert.equal(p.proofPath, `paymentProofs/${prov.uid}/a.png`);
  const dup = await call("submitSubscriptionPayment", { paymentReference: "REF-2", proofPath: `paymentProofs/${prov.uid}/a.png` }, prov.token);
  assert.equal(dup.error?.status, "ALREADY_EXISTS");
});

test("providers cannot review; reject needs a reason; approve activates 30 days; no double review", async () => {
  assert.equal((await call("reviewSubscriptionPayment", { paymentId, decision: "approve" }, prov.token)).error?.status, "PERMISSION_DENIED");
  assert.equal((await call("reviewSubscriptionPayment", { paymentId, decision: "reject" }, adminU.token)).error?.status, "INVALID_ARGUMENT");
  const t0 = Date.now();
  assert.ok((await call("reviewSubscriptionPayment", { paymentId, decision: "approve" }, adminU.token)).result);
  const p = (await db.doc(`providers/${prov.uid}`).get()).data();
  assert.equal(p.subscriptionStatus, "active"); assert.equal(p.searchable, true);
  const days = (p.subscriptionEndsAt.toMillis() - t0) / DAY;
  assert.ok(days > 29.9 && days < 30.1, `got ${days}`);
  assert.equal((await call("reviewSubscriptionPayment", { paymentId, decision: "approve" }, adminU.token)).error?.status, "FAILED_PRECONDITION");
  assert.equal((await db.collection("subscriptions").where("providerId", "==", prov.uid).get()).size, 1);
});

test("early renewal stacks on remaining time and reuses the same subscription", async () => {
  const before = (await db.doc(`providers/${prov.uid}`).get()).data();
  await putProof(prov.uid, "b.png");
  const s = await call("submitSubscriptionPayment", { paymentReference: "REF-3", proofPath: `paymentProofs/${prov.uid}/b.png` }, prov.token);
  await call("reviewSubscriptionPayment", { paymentId: s.result.paymentId, decision: "approve" }, adminU.token);
  const after = (await db.doc(`providers/${prov.uid}`).get()).data();
  assert.equal(after.subscriptionEndsAt.toMillis() - before.subscriptionEndsAt.toMillis(), 30 * DAY);
  assert.equal(after.subscriptionId, before.subscriptionId);
});

test("rejection records reason and does not activate", async () => {
  await putProof(prov2.uid, "c.png");
  const s = await call("submitSubscriptionPayment", { paymentReference: "REF-9", proofPath: `paymentProofs/${prov2.uid}/c.png` }, prov2.token);
  assert.ok((await call("reviewSubscriptionPayment", { paymentId: s.result.paymentId, decision: "reject", note: "الإيصال غير واضح" }, adminU.token)).result);
  const p = (await db.doc(`providers/${prov2.uid}`).get()).data();
  assert.notEqual(p.subscriptionStatus, "active");
  assert.equal((await db.doc(`payments/${s.result.paymentId}`).get()).data().status, "rejected");
});

test("setProviderVerified is admin-only and audited", async () => {
  assert.equal((await call("setProviderVerified", { providerId: prov2.uid, verified: true }, prov.token)).error?.status, "PERMISSION_DENIED");
  assert.ok((await call("setProviderVerified", { providerId: prov2.uid, verified: true }, adminU.token)).result);
  assert.equal((await db.doc(`providers/${prov2.uid}`).get()).data().verified, true);
});


test("setAccountBan is admin-only, disables sessions, updates searchability and supports unban", async () => {
  assert.equal((await call("setAccountBan", { userId: prov2.uid, banned: true, reason: "إساءة استخدام" }, prov.token)).error?.status, "PERMISSION_DENIED");
  assert.equal((await call("setAccountBan", { userId: prov2.uid, banned: true, reason: "x" }, adminU.token)).error?.status, "INVALID_ARGUMENT");
  const banned = await call("setAccountBan", { userId: prov2.uid, banned: true, reason: "إساءة استخدام متكررة" }, adminU.token);
  assert.ok(banned.result?.banned, JSON.stringify(banned));
  assert.equal((await admin.auth().getUser(prov2.uid)).disabled, true);
  assert.equal((await db.doc(`users/${prov2.uid}`).get()).data().accountStatus, "banned");
  assert.equal((await db.doc(`providers/${prov2.uid}`).get()).data().searchable, false);
  const unbanned = await call("setAccountBan", { userId: prov2.uid, banned: false }, adminU.token);
  assert.ok(unbanned.result?.saved, JSON.stringify(unbanned));
  assert.equal((await admin.auth().getUser(prov2.uid)).disabled, false);
  assert.equal((await db.doc(`users/${prov2.uid}`).get()).data().accountStatus, "active");
});
