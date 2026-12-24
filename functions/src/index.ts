import * as admin from "firebase-admin";
import * as functions from "firebase-functions/v1";

admin.initializeApp();
const db = admin.firestore();
const REGION = "europe-west1";

async function sendToUser(uid: string, title: string, body: string, data?: Record<string, string>) {
  const tokSnap = await db.collection("users").doc(uid).collection("tokens").get();
  if (tokSnap.empty) return;

  const tokens = tokSnap.docs.map((d) => d.id);
  const res = await admin.messaging().sendEachForMulticast({
    tokens,
    notification: { title, body },
    data,
  });

  const deadDeletes: Promise<unknown>[] = [];
  res.responses.forEach((r, idx) => {
    if (!r.success) {
      const code = r.error?.code;
      if (
        code === "messaging/registration-token-not-registered" ||
        code === "messaging/invalid-registration-token"
      ) {
        deadDeletes.push(tokSnap.docs[idx].ref.delete());
      }
    }
  });
  await Promise.all(deadDeletes);
}

export const onRequestCreated = functions
  .region(REGION)
  .firestore.document("requests/{requestId}")
  .onCreate(async (snap, context) => {
    const req = snap.data();
    if (!req?.providerId) return;
    await sendToUser(
      req.providerId,
      "طلب خدمة جديد",
      `لديك طلب جديد من ${req.customerName || "عميل"}`,
      { requestId: context.params.requestId }
    );
  });

export const onRequestUpdated = functions
  .region(REGION)
  .firestore.document("requests/{requestId}")
  .onUpdate(async (change, context) => {
    const before = change.before.data();
    const after = change.after.data();
    const requestId = context.params.requestId;

    if (before.status !== after.status && after.customerId) {
      const statusMessages: Record<string, string> = {
        accepted: `وافق ${after.providerName || "المزوّد"} على طلبك`,
        declined: `اعتذر ${after.providerName || "المزوّد"} عن تلبية الطلب`,
        on_the_way: `${after.providerName || "المزوّد"} في الطريق إليك`,
        arrived: `وصل ${after.providerName || "المزوّد"} إلى موقعك`,
        completed: "تم إكمال الخدمة بنجاح، يمكنك التقييم الآن",
      };
      const msg = statusMessages[after.status];
      if (msg) {
        await sendToUser(after.customerId, "تحديث حالة الطلب", msg, { requestId });
      }
    }

    if (before.rating == null && Number.isInteger(after.rating) && after.rating >= 1 && after.rating <= 5 && after.providerId) {
      const provRef = db.collection("providers").doc(after.providerId);
      const revRef = provRef.collection("reviews").doc(requestId);

      await db.runTransaction(async (tx) => {
        const provSnap = await tx.get(provRef);
        if (!provSnap.exists) return;

        const pData = provSnap.data() || {};
        const nextSum = (pData.ratingSum || 0) + after.rating;
        const nextCount = (pData.ratingCount || 0) + 1;

        tx.update(provRef, {
          ratingSum: nextSum,
          ratingCount: nextCount,
        });
        tx.set(revRef, {
          customerId: after.customerId,
          customerName: after.customerName || "",
          rating: after.rating,
          review: after.review || "",
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
        });
      });
    }
  });

export const expireRequests = functions
  .region(REGION)
  .pubsub.schedule("every 5 minutes")
  .onRun(async () => {
    const now = admin.firestore.Timestamp.now();
    const snap = await db
      .collection("requests")
      .where("status", "==", "new")
      .where("expiresAt", "<=", now)
      .limit(200)
      .get();

    if (snap.empty) return;

    const batch = db.batch();
    const toNotify: { customerId: string; requestId: string }[] = [];
    for (const doc of snap.docs) {
      batch.update(doc.ref, {
        status: "expired",
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      const data = doc.data();
      if (data.customerId) toNotify.push({ customerId: data.customerId, requestId: doc.id });
    }
    // Commit first so a failure cannot leave customers notified about
    // requests that were never expired (and the next run does not re-notify).
    await batch.commit();
    await Promise.all(
      toNotify.map((n) =>
        sendToUser(
          n.customerId,
          "انتهت مهلة الطلب",
          "لم يتم الرد على طلبك خلال المهلة المحددة، يمكنك اختيار مزوّد آخر.",
          { requestId: n.requestId }
        ).catch(() => null)
      )
    );
  });

export const onUserDeleted = functions
  .region(REGION)
  .auth.user()
  .onDelete(async (user) => {
    const uid = user.uid;
    const activeStatuses = ["new", "accepted", "on_the_way", "arrived"];

    const customersToNotify: string[] = [];
    let providerCursor: FirebaseFirestore.QueryDocumentSnapshot | undefined;
    while (true) {
      let providerQuery = db.collection("requests").where("providerId", "==", uid)
        .orderBy(admin.firestore.FieldPath.documentId()).limit(400);
      if (providerCursor) providerQuery = providerQuery.startAfter(providerCursor) as typeof providerQuery;
      const providerReqs = await providerQuery.get();
      if (providerReqs.empty) break;
      const batch = db.batch();
      for (const requestDoc of providerReqs.docs) {
        const data = requestDoc.data();
        const patch: Record<string, unknown> = { providerName: "مزوّد محذوف", providerAccountDeleted: true };
        if (activeStatuses.includes(data.status)) {
          patch.status = "cancelled";
          patch.cancelReason = "provider_deleted";
          patch.updatedAt = admin.firestore.FieldValue.serverTimestamp();
          if (data.customerId) customersToNotify.push(data.customerId);
        }
        batch.update(requestDoc.ref, patch);
      }
      await batch.commit();
      providerCursor = providerReqs.docs[providerReqs.docs.length - 1];
      if (providerReqs.size < 400) break;
    }

    await Promise.all(customersToNotify.map((cid) =>
      sendToUser(cid, "أنجز لي", "المزوّد لم يعد متاحًا، تم إلغاء الطلب النشط.").catch(() => null)
    ));

    // Delete ALL of the user's own requests (paged, not just the first 200).
    while (true) {
      const customerReqs = await db
        .collection("requests")
        .where("customerId", "==", uid)
        .limit(200)
        .get();
      if (customerReqs.empty) break;
      for (const doc of customerReqs.docs) await db.recursiveDelete(doc.ref);
    }

    await db.recursiveDelete(db.collection("providers").doc(uid));
    await db.recursiveDelete(db.collection("users").doc(uid));

    // Remove uploaded identity/payment evidence. Financial ledger metadata is retained
    // separately; configure retention/redaction with local legal/accounting advice.
    const bucket = admin.storage().bucket();
    await Promise.all([
      bucket.deleteFiles({ prefix: `verification/${uid}/` }),
      bucket.deleteFiles({ prefix: `paymentProofs/${uid}/` }),
    ]).catch(() => null);
    let paymentCursor: FirebaseFirestore.QueryDocumentSnapshot | undefined;
    while (true) {
      let paymentQuery = db.collection("payments").where("providerId", "==", uid)
        .orderBy(admin.firestore.FieldPath.documentId()).limit(400);
      if (paymentCursor) paymentQuery = paymentQuery.startAfter(paymentCursor) as typeof paymentQuery;
      const payments = await paymentQuery.get();
      if (payments.empty) break;
      const paymentBatch = db.batch();
      for (const payment of payments.docs) paymentBatch.update(payment.ref, {
        proofPath: admin.firestore.FieldValue.delete(),
        paymentReference: admin.firestore.FieldValue.delete(),
        personalDataRemovedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      await paymentBatch.commit();
      paymentCursor = payments.docs[payments.docs.length - 1];
      if (payments.size < 400) break;
    }
  });


// ---------------------------------------------------------------------------
// Manual monthly subscriptions: providers submit proof; only admins activate access.
// ---------------------------------------------------------------------------
// App Check enforcement is opt-in: set ENFORCE_APP_CHECK=true in functions/.env
// only AFTER App Check (Play Integrity) is registered and tested in Firebase.
const ENFORCE_APP_CHECK = process.env.ENFORCE_APP_CHECK === "true";
const callable = functions.runWith({ enforceAppCheck: ENFORCE_APP_CHECK }).region(REGION).https;
const HttpsError = functions.https.HttpsError;
const PLAN_ID = "monthly";
const ALLOWED_CURRENCIES = ["JOD", "AED"];
const DAY_MS = 24 * 60 * 60 * 1000;

async function requireAdmin(context: functions.https.CallableContext): Promise<string> {
  if (!context.auth) throw new HttpsError("unauthenticated", "Sign-in required.");
  const snap = await db.collection("admins").doc(context.auth.uid).get();
  if (!snap.exists) throw new HttpsError("permission-denied", "Admin access required.");
  return context.auth.uid;
}

function audit(
  tx: FirebaseFirestore.Transaction | FirebaseFirestore.WriteBatch | null,
  adminUid: string,
  action: string,
  target: Record<string, unknown>
) {
  const ref = db.collection("auditLogs").doc();
  const doc = { adminUid, action, target, createdAt: admin.firestore.FieldValue.serverTimestamp() };
  if (tx) (tx as FirebaseFirestore.WriteBatch).set(ref, doc);
  else return ref.set(doc);
  return Promise.resolve();
}

export const submitSubscriptionPayment = callable.onCall(async (data, context) => {
  if (!context.auth) throw new HttpsError("unauthenticated", "Sign-in required.");
  const uid = context.auth.uid;

  const provider = await db.collection("providers").doc(uid).get();
  if (!provider.exists) throw new HttpsError("failed-precondition", "Provider profile not found.");

  const planSnap = await db.collection("subscriptionPlans").doc(PLAN_ID).get();
  const plan = planSnap.data();
  if (!planSnap.exists || plan?.active !== true || !(Number(plan?.price) > 0)) {
    throw new HttpsError("failed-precondition", "No active subscription plan.");
  }

  const reference = String(data?.paymentReference || "").trim();
  const proofPath = String(data?.proofPath || "").trim();
  if (reference.length < 4 || reference.length > 120) {
    throw new HttpsError("invalid-argument", "Enter a valid payment reference.");
  }
  // The path must live under the caller's own folder: no URLs, no traversal.
  const prefix = `paymentProofs/${uid}/`;
  if (!proofPath.startsWith(prefix) || proofPath.length > 300 || proofPath.includes("..") ||
      proofPath.slice(prefix.length).includes("/")) {
    throw new HttpsError("invalid-argument", "Invalid proof path.");
  }
  const [exists] = await admin.storage().bucket().file(proofPath).exists();
  if (!exists) throw new HttpsError("failed-precondition", "Proof file was not uploaded.");

  // One pending payment at a time prevents queue flooding.
  const pending = await db.collection("payments")
    .where("providerId", "==", uid).where("status", "==", "pending_review").limit(1).get();
  if (!pending.empty) throw new HttpsError("already-exists", "You already have a payment under review.");

  const paymentRef = db.collection("payments").doc();
  await paymentRef.set({
    providerId: uid,
    planId: PLAN_ID,
    amount: plan!.price,
    currency: plan!.currency || "JOD",
    status: "pending_review",
    paymentReference: reference,
    proofPath,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  });
  return { paymentId: paymentRef.id };
});

export const reviewSubscriptionPayment = callable.onCall(async (data, context) => {
  const adminUid = await requireAdmin(context);
  const paymentId = String(data?.paymentId || "");
  const decision = String(data?.decision || "");
  const note = String(data?.note || "").slice(0, 500);
  if (!paymentId || !["approve", "reject"].includes(decision)) {
    throw new HttpsError("invalid-argument", "Invalid review request.");
  }
  if (decision === "reject" && note.length < 3) {
    throw new HttpsError("invalid-argument", "A rejection reason is required.");
  }

  const paymentRef = db.collection("payments").doc(paymentId);
  let providerId = "";

  await db.runTransaction(async (tx) => {
    const paymentSnap = await tx.get(paymentRef);
    if (!paymentSnap.exists) throw new HttpsError("not-found", "Payment not found.");
    const payment = paymentSnap.data()!;
    if (payment.status !== "pending_review") {
      throw new HttpsError("failed-precondition", "Payment was already reviewed.");
    }
    providerId = payment.providerId;

    const provRef = db.collection("providers").doc(providerId);
    const provSnap = await tx.get(provRef);
    if (!provSnap.exists) throw new HttpsError("failed-precondition", "Provider no longer exists.");
    const prov = provSnap.data()!;

    const review = {
      status: decision === "approve" ? "paid" : "rejected",
      reviewedBy: adminUid,
      reviewedAt: admin.firestore.FieldValue.serverTimestamp(),
      reviewNote: note,
    };

    if (decision === "approve") {
      const nowMs = Date.now();
      const currentEnd: FirebaseFirestore.Timestamp | undefined = prov.subscriptionEndsAt;
      const stillActive = prov.subscriptionStatus === "active" && !!prov.subscriptionId &&
        !!currentEnd && currentEnd.toMillis() > nowMs;
      // Renewing early stacks on top of the remaining time instead of wasting it.
      const baseMs = stillActive ? currentEnd!.toMillis() : nowMs;
      const end = admin.firestore.Timestamp.fromMillis(baseMs + 30 * DAY_MS);

      let subId: string;
      if (stillActive) {
        subId = prov.subscriptionId;
        tx.update(db.collection("subscriptions").doc(subId), {
          endAt: end,
          paymentIds: admin.firestore.FieldValue.arrayUnion(paymentId),
        });
      } else {
        const subRef = db.collection("subscriptions").doc();
        subId = subRef.id;
        tx.set(subRef, {
          providerId, planId: payment.planId, paymentIds: [paymentId],
          amount: payment.amount, currency: payment.currency, status: "active",
          startAt: admin.firestore.Timestamp.fromMillis(nowMs), endAt: end,
          autoRenew: false, createdAt: admin.firestore.FieldValue.serverTimestamp(),
        });
      }
      tx.update(paymentRef, { ...review, subscriptionId: subId });
      tx.set(provRef, { subscriptionStatus: "active", subscriptionId: subId, subscriptionEndsAt: end, searchable: true }, { merge: true });
    } else {
      tx.update(paymentRef, review);
    }
    audit(tx, adminUid, `payment_${decision}`, { paymentId, providerId });
  });

  await sendToUser(
    providerId,
    "أنجز لي",
    decision === "approve" ? "تم تفعيل اشتراكك لمدة 30 يومًا." : `تم رفض إيصال الدفع: ${note}`
  ).catch(() => null);
  return { reviewed: true };
});

export const updateMonthlyPlan = callable.onCall(async (data, context) => {
  const adminUid = await requireAdmin(context);
  const price = Number(data?.price);
  const currency = String(data?.currency || "JOD");
  const instructions = String(data?.paymentInstructions || "").slice(0, 1000);
  if (!Number.isFinite(price) || price <= 0 || price > 10000) {
    throw new HttpsError("invalid-argument", "Price must be greater than zero.");
  }
  if (!ALLOWED_CURRENCIES.includes(currency)) throw new HttpsError("invalid-argument", "Unsupported currency.");
  await db.collection("subscriptionPlans").doc(PLAN_ID).set({
    name: "Professional Monthly", price, currency, durationDays: 30,
    active: data?.active !== false, paymentInstructions: instructions,
    updatedAt: admin.firestore.FieldValue.serverTimestamp(), updatedBy: adminUid,
  }, { merge: true });
  await audit(null, adminUid, "plan_updated", { price, currency, active: data?.active !== false });
  return { saved: true };
});

export const setProviderVerified = callable.onCall(async (data, context) => {
  const adminUid = await requireAdmin(context);
  const providerId = String(data?.providerId || "");
  const verified = data?.verified === true;
  if (!providerId) throw new HttpsError("invalid-argument", "providerId required.");
  const ref = db.collection("providers").doc(providerId);
  if (!(await ref.get()).exists) throw new HttpsError("not-found", "Provider not found.");
  await ref.update({ verified });
  await audit(null, adminUid, verified ? "provider_verified" : "provider_unverified", { providerId });
  return { saved: true };
});

// Account moderation is server-only. Disabling Auth immediately blocks new sessions;
// revoking refresh tokens invalidates existing sessions. Firestore status is retained
// as an auditable source of truth and for Rules enforcement.
export const setAccountBan = callable.onCall(async (data, context) => {
  const adminUid = await requireAdmin(context);
  const targetUid = String(data?.userId || "").trim();
  const banned = data?.banned === true;
  const reason = String(data?.reason || "").trim().slice(0, 500);
  if (!targetUid || targetUid.length > 128 || targetUid === adminUid) {
    throw new HttpsError("invalid-argument", "Invalid account target.");
  }
  if (banned && reason.length < 3) {
    throw new HttpsError("invalid-argument", "A clear ban reason is required.");
  }
  const adminTarget = await db.collection("admins").doc(targetUid).get();
  if (adminTarget.exists) throw new HttpsError("permission-denied", "Admin accounts cannot be banned here.");
  const userRef = db.collection("users").doc(targetUid);
  const providerRef = db.collection("providers").doc(targetUid);
  const [userSnap, providerSnap] = await Promise.all([userRef.get(), providerRef.get()]);
  if (!userSnap.exists && !providerSnap.exists) throw new HttpsError("not-found", "Account not found.");
  if (!banned && userSnap.exists && userSnap.data()?.adminBanned !== true && providerSnap.data()?.accountStatus !== "banned") {
    throw new HttpsError("failed-precondition", "This account is not banned by moderation.");
  }

  // Ensure Auth account exists before committing the moderation state.
  try {
    await admin.auth().updateUser(targetUid, { disabled: banned });
    if (banned) await admin.auth().revokeRefreshTokens(targetUid);
  } catch (error) {
    throw new HttpsError("failed-precondition", "Could not update the authentication account.");
  }

  const now = admin.firestore.FieldValue.serverTimestamp();
  const batch = db.batch();
  batch.set(userRef, {
    accountStatus: banned ? "banned" : "active",
    adminBanned: banned,
    banReason: banned ? reason : admin.firestore.FieldValue.delete(),
    bannedAt: banned ? now : admin.firestore.FieldValue.delete(),
    bannedBy: banned ? adminUid : admin.firestore.FieldValue.delete(),
    updatedAt: now,
  }, { merge: true });
  if (providerSnap.exists) batch.set(providerRef, {
    accountStatus: banned ? "banned" : "active",
    searchable: banned ? false : (providerSnap.data()?.subscriptionStatus === "active" && providerSnap.data()?.verified === true),
    updatedAt: now,
  }, { merge: true });
  await batch.commit();
  await audit(null, adminUid, banned ? "account_banned" : "account_unbanned", { userId: targetUid, reason });
  return { saved: true, banned };
});

export const resolveReport = callable.onCall(async (data, context) => {
  const adminUid = await requireAdmin(context);
  const reportId = String(data?.reportId || "");
  const action = String(data?.action || "");
  const note = String(data?.note || "").slice(0, 500);
  if (!reportId || !["resolve", "dismiss"].includes(action)) {
    throw new HttpsError("invalid-argument", "Invalid report action.");
  }
  const ref = db.collection("reports").doc(reportId);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Report not found.");
  await ref.update({
    status: action === "resolve" ? "resolved" : "dismissed",
    reviewedBy: adminUid,
    reviewedAt: admin.firestore.FieldValue.serverTimestamp(),
    reviewNote: note,
  });
  await audit(null, adminUid, `report_${action}`, { reportId });
  return { saved: true };
});

export const expireProviderSubscriptions = functions.region(REGION).pubsub
  .schedule("every day 02:00").onRun(async () => {
    const now = admin.firestore.Timestamp.now();
    // Loop so a backlog larger than one page is still fully processed.
    for (let page = 0; page < 20; page++) {
      const expired = await db.collection("subscriptions")
        .where("status", "==", "active").where("endAt", "<=", now).limit(300).get();
      if (expired.empty) return;
      const batch = db.batch();
      for (const doc of expired.docs) {
        batch.update(doc.ref, { status: "expired", expiredAt: admin.firestore.FieldValue.serverTimestamp() });
        batch.set(db.collection("providers").doc(doc.data().providerId),
          { subscriptionStatus: "expired", searchable: false }, { merge: true });
      }
      await batch.commit();
      if (expired.size < 300) return;
    }
  });
