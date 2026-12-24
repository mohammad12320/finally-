// Run:  firebase emulators:exec --only firestore,storage "npm --prefix tests run test:rules"
const { test, before, after, beforeEach } = require("node:test");
const fs = require("node:fs");
const path = require("node:path");
const {
  initializeTestEnvironment, assertSucceeds, assertFails,
} = require("@firebase/rules-unit-testing");
const { doc, getDoc, setDoc, updateDoc, addDoc, collection, writeBatch, serverTimestamp, Timestamp } = require("firebase/firestore");
const { ref, uploadBytes, getBytes } = require("firebase/storage");

const root = path.join(__dirname, "..");
let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-anjezli",
    firestore: { rules: fs.readFileSync(path.join(root, "firestore.rules"), "utf8") },
    storage: { rules: fs.readFileSync(path.join(root, "storage.rules"), "utf8") },
  });
});
after(() => env.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.clearStorage();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, "admins/adminUid"), { role: "owner" });
    await setDoc(doc(db, "payments/p1"), { providerId: "prov1", status: "pending_review" });
    await setDoc(doc(db, "subscriptions/s1"), { providerId: "prov1", status: "active" });
    await setDoc(doc(db, "providers/prov1"), { verified: true, subscriptionStatus: "active", searchable: true, ratingSum: 0, ratingCount: 0, name: "A" });
    await setDoc(doc(db, "providers/provExpired"), { verified: true, subscriptionStatus: "expired", searchable: false, ratingSum: 0, ratingCount: 0 });
    await setDoc(doc(db, "users/bannedUser"), { accountStatus: "banned" });
    await setDoc(doc(db, "payments/pBanned"), { providerId: "bannedUser", status: "pending_review" });
    await setDoc(doc(db, "auditLogs/l1"), { action: "x" });
  });
});

const as = (uid) => env.authenticatedContext(uid);
const tinyPng = new Uint8Array([137, 80, 78, 71]);

// ---------- Firestore ----------
test("provider reads only own payments; others and anonymous cannot", async () => {
  await assertSucceeds(getDoc(doc(as("prov1").firestore(), "payments/p1")));
  await assertFails(getDoc(doc(as("other").firestore(), "payments/p1")));
  await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), "payments/p1")));
  await assertSucceeds(getDoc(doc(as("adminUid").firestore(), "payments/p1")));
});

test("banned accounts cannot access private collections or create service requests", async () => {
  const db = as("bannedUser").firestore();
  await assertFails(getDoc(doc(db, "users/bannedUser")));
  await assertFails(getDoc(doc(db, "payments/pBanned")));
  await assertFails(setDoc(doc(db, "providers/bannedUser"), { name: "x", verified: false, ratingSum: 0, ratingCount: 0 }));
});

test("no client can write payments, subscriptions, plans, admins or audit logs", async () => {
  for (const uid of ["prov1", "adminUid"]) {
    const db = as(uid).firestore();
    await assertFails(setDoc(doc(db, "payments/new"), { providerId: uid, status: "paid" }));
    await assertFails(updateDoc(doc(db, "payments/p1"), { status: "paid" }));
    await assertFails(setDoc(doc(db, "subscriptions/new"), { providerId: uid }));
    await assertFails(setDoc(doc(db, "subscriptionPlans/monthly"), { price: 1 }));
    await assertFails(setDoc(doc(db, "admins/" + uid), { role: "owner" }));
    await assertFails(addDoc(collection(db, "auditLogs"), { action: "forged" }));
  }
});

test("audit logs are readable by admins only", async () => {
  await assertSucceeds(getDoc(doc(as("adminUid").firestore(), "auditLogs/l1")));
  await assertFails(getDoc(doc(as("prov1").firestore(), "auditLogs/l1")));
});

test("provider cannot self-grant subscription, verification or searchability", async () => {
  const db = as("prov1").firestore();
  for (const patch of [{ subscriptionStatus: "trial" }, { searchable: false }, { verified: false }, { subscriptionEndsAt: new Date() }, { subscriptionId: "x" }]) {
    await assertFails(updateDoc(doc(db, "providers/prov1"), patch));
  }
  await assertSucceeds(updateDoc(doc(db, "providers/prov1"), { bio: "hello" }));
});

test("a normal user cannot read the admins collection of someone else", async () => {
  await assertFails(getDoc(doc(as("prov1").firestore(), "admins/adminUid")));
  await assertSucceeds(getDoc(doc(as("adminUid").firestore(), "admins/adminUid")));
});

const reqData = (over = {}) => ({
  customerId: "cust1", customerName: "Ali", providerId: "prov1", providerName: "A",
  serviceId: "plumber", when: "now", description: "leak", status: "new",
  expiresAt: Timestamp.fromMillis(Date.now() + 15 * 60 * 1000),
  createdAt: serverTimestamp(), updatedAt: serverTimestamp(), ...over,
});

test("customer creates a request + shared phone in ONE batch (as the app does)", async () => {
  const db = as("cust1").firestore();
  const b = writeBatch(db);
  b.set(doc(db, "requests/r1"), reqData());
  b.set(doc(db, "requests/r1/shared/customerPhone"), { phone: "+962790000000" });
  await assertSucceeds(b.commit());
});

test("address is hidden from the provider until the request is accepted", async () => {
  const db = as("cust1").firestore();
  const b = writeBatch(db);
  b.set(doc(db, "requests/ra"), reqData());
  b.set(doc(db, "requests/ra/shared/customerAddress"), { address: "Dubai Marina, Tower 1" });
  await assertSucceeds(b.commit());
  const pid = reqData().providerId;
  const p = as(pid).firestore();
  await assertFails(getDoc(doc(p, "requests/ra/shared/customerAddress")));
  await assertSucceeds(updateDoc(doc(p, "requests/ra"), { status: "accepted", updatedAt: serverTimestamp() }));
  await assertSucceeds(getDoc(doc(p, "requests/ra/shared/customerAddress")));
});

test("customers cannot create a request for an expired provider or with bad fields", async () => {
  const db = as("cust1").firestore();
  await assertFails(setDoc(doc(db, "requests/bad"), reqData({ providerId: "provExpired" })));
  await assertFails(setDoc(doc(db, "requests/bad2"), reqData({ customerId: "someoneElse" })));
  await assertFails(setDoc(doc(db, "requests/bad3"), reqData({ description: "x".repeat(1001) })));
  await assertFails(setDoc(doc(db, "requests/bad4"), reqData({ when: "never" })));
  await assertFails(setDoc(doc(db, "requests/bad5"), reqData({ extra: 1 })));
  await assertFails(setDoc(doc(db, "requests/bad6"), reqData({ expiresAt: Timestamp.fromMillis(Date.now() + 48 * 3600 * 1000) })));
});

test("provider accepts + shares phone in one batch; parties read shared phones; strangers cannot", async () => {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), "requests/r2"), { customerId: "cust1", providerId: "prov1", status: "new" });
  });
  const pdb = as("prov1").firestore();
  const b = writeBatch(pdb);
  b.update(doc(pdb, "requests/r2"), { status: "accepted", updatedAt: serverTimestamp() });
  b.set(doc(pdb, "requests/r2/shared/providerPhone"), { phone: "+962791111111" });
  await assertSucceeds(b.commit());
  await assertSucceeds(getDoc(doc(as("cust1").firestore(), "requests/r2/shared/providerPhone")));
  await assertSucceeds(getDoc(doc(pdb, "requests/r2/shared/providerPhone")));
  await assertFails(getDoc(doc(as("stranger").firestore(), "requests/r2/shared/providerPhone")));
  // a customer cannot forge the provider phone
  await assertFails(setDoc(doc(as("cust1").firestore(), "requests/r2/shared/providerPhone"), { phone: "1" }));
});

test("chat: only parties read/write messages, only while the request is live", async () => {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const d = ctx.firestore();
    await setDoc(doc(d, "requests/live"), { customerId: "cust1", providerId: "prov1", status: "accepted" });
    await setDoc(doc(d, "requests/done"), { customerId: "cust1", providerId: "prov1", status: "completed" });
    await setDoc(doc(d, "requests/live/messages/m0"), { senderId: "cust1", text: "hi" });
  });
  const msg = (uid, text = "hello") => ({ senderId: uid, text, createdAt: serverTimestamp() });
  await assertSucceeds(addDoc(collection(as("cust1").firestore(), "requests/live/messages"), msg("cust1")));
  await assertSucceeds(addDoc(collection(as("prov1").firestore(), "requests/live/messages"), msg("prov1")));
  await assertFails(addDoc(collection(as("cust1").firestore(), "requests/live/messages"), msg("prov1")));
  await assertFails(addDoc(collection(as("stranger").firestore(), "requests/live/messages"), msg("stranger")));
  await assertFails(addDoc(collection(as("cust1").firestore(), "requests/done/messages"), msg("cust1")));
  await assertSucceeds(getDoc(doc(as("prov1").firestore(), "requests/live/messages/m0")));
  await assertFails(getDoc(doc(as("stranger").firestore(), "requests/live/messages/m0")));
});

test("live tracking: only the assigned provider writes while on_the_way; only parties read", async () => {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const d = ctx.firestore();
    await setDoc(doc(d, "requests/trk"), { customerId: "cust1", providerId: "prov1", status: "on_the_way" });
    await setDoc(doc(d, "requests/trkAccepted"), { customerId: "cust1", providerId: "prov1", status: "accepted" });
    await setDoc(doc(d, "requests/trkDone"), { customerId: "cust1", providerId: "prov1", status: "completed" });
  });
  const pos = (extra = {}) => ({ lat: 25.2, lng: 55.27, heading: 90, updatedAt: serverTimestamp(), ...extra });
  const prov = as("prov1").firestore();
  await assertSucceeds(setDoc(doc(prov, "requests/trk/tracking/provider"), pos()));
  await assertFails(setDoc(doc(prov, "requests/trkAccepted/tracking/provider"), pos()));
  await assertFails(setDoc(doc(prov, "requests/trkDone/tracking/provider"), pos()));
  await assertFails(setDoc(doc(prov, "requests/trk/tracking/provider"), pos({ lat: 200 })));
  await assertFails(setDoc(doc(prov, "requests/trk/tracking/provider"), pos({ extra: 1 })));
  await assertFails(setDoc(doc(prov, "requests/trk/tracking/other"), pos()));
  await assertFails(setDoc(doc(as("cust1").firestore(), "requests/trk/tracking/provider"), pos()));
  await assertFails(setDoc(doc(as("stranger").firestore(), "requests/trk/tracking/provider"), pos()));
  await assertSucceeds(getDoc(doc(as("cust1").firestore(), "requests/trk/tracking/provider")));
  await assertSucceeds(getDoc(doc(prov, "requests/trk/tracking/provider")));
  await assertFails(getDoc(doc(as("stranger").firestore(), "requests/trk/tracking/provider")));
  await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), "requests/trk/tracking/provider")));
});

test("a new provider cannot create its own profile as verified/subscribed/searchable", async () => {
  const db = as("newProv").firestore();
  const base = { name: "N", service: "plumber", verified: false, ratingSum: 0, ratingCount: 0 };
  await assertSucceeds(setDoc(doc(db, "providers/newProv"), base));
  await assertFails(setDoc(doc(db, "providers/newProv2"), { ...base, subscriptionStatus: "active", searchable: true }));
  await assertFails(setDoc(doc(db, "providers/newProv3"), { ...base, verified: true }));
});

test("reports: validated create, admin-only read, nobody can edit from the client", async () => {
  const db = as("cust1").firestore();
  const ok = { reporterId: "cust1", targetId: "prov1", requestId: "r1", reason: "abusive", status: "open", createdAt: serverTimestamp() };
  await assertSucceeds(setDoc(doc(db, "reports/a"), ok));
  await assertFails(setDoc(doc(db, "reports/b"), { ...ok, reporterId: "other" }));
  await assertFails(setDoc(doc(db, "reports/c"), { ...ok, reason: "x" }));
  await assertFails(setDoc(doc(db, "reports/d"), { ...ok, reason: "y".repeat(501) }));
  await assertFails(setDoc(doc(db, "reports/e"), { ...ok, status: "resolved" }));
  await assertFails(getDoc(doc(db, "reports/a")));
  await assertSucceeds(getDoc(doc(as("adminUid").firestore(), "reports/a")));
  await assertFails(updateDoc(doc(as("adminUid").firestore(), "reports/a"), { status: "resolved" }));
});

// ---------- Storage ----------
test("provider uploads own receipt (image, <5MB) and reads it; others cannot", async () => {
  const mine = as("prov1").storage();
  await assertSucceeds(uploadBytes(ref(mine, "paymentProofs/prov1/a.png"), tinyPng, { contentType: "image/png" }));
  await assertSucceeds(getBytes(ref(mine, "paymentProofs/prov1/a.png")));
  await assertFails(getBytes(ref(as("other").storage(), "paymentProofs/prov1/a.png")));
  await assertFails(getBytes(ref(env.unauthenticatedContext().storage(), "paymentProofs/prov1/a.png")));
  await assertSucceeds(getBytes(ref(as("adminUid").storage(), "paymentProofs/prov1/a.png")));
});

test("receipt upload rejects other folders, non-images and oversize files", async () => {
  const s = as("prov1").storage();
  await assertFails(uploadBytes(ref(s, "paymentProofs/other/a.png"), tinyPng, { contentType: "image/png" }));
  await assertFails(uploadBytes(ref(s, "paymentProofs/prov1/a.html"), tinyPng, { contentType: "text/html" }));
  await assertFails(uploadBytes(ref(s, "paymentProofs/prov1/big.png"), new Uint8Array(5 * 1024 * 1024 + 1), { contentType: "image/png" }));
  await assertFails(uploadBytes(ref(env.unauthenticatedContext().storage(), "paymentProofs/prov1/a.png"), tinyPng, { contentType: "image/png" }));
});

test("receipts cannot be overwritten after upload (evidence is immutable)", async () => {
  const s = as("prov1").storage();
  const p = "paymentProofs/prov1/immutable-" + Date.now() + ".png";
  await assertSucceeds(uploadBytes(ref(s, p), tinyPng, { contentType: "image/png" }));
  await assertFails(uploadBytes(ref(s, p), tinyPng, { contentType: "image/png" }));
});

test("banned accounts cannot upload or read private Storage evidence", async () => {
  const s = as("bannedUser").storage();
  await assertFails(uploadBytes(ref(s, "paymentProofs/bannedUser/blocked.png"), tinyPng, { contentType: "image/png" }));
  await assertFails(getBytes(ref(s, "paymentProofs/prov1/any.png")));
});
