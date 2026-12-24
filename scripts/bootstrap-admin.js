#!/usr/bin/env node
/**
 * One-time, out-of-band owner setup. Run from YOUR machine, never from the app.
 *
 *   cd scripts && npm install
 *   gcloud auth application-default login        # or set GOOGLE_APPLICATION_CREDENTIALS
 *   node bootstrap-admin.js --project <firebase-project-id> --email owner@example.com
 *
 * Steps it performs:
 *   1. Looks up the existing Firebase Auth user by email (create it first in the console
 *      with a strong, unique password; enable MFA/2FA on that mailbox).
 *   2. Refuses to run if an admin already exists (unless --add-another is given).
 *   3. Creates admins/{uid} and, if missing, an INACTIVE subscriptionPlans/monthly doc,
 *      so providers cannot subscribe until an admin sets the real price.
 * Against the emulator: set FIRESTORE_EMULATOR_HOST and FIREBASE_AUTH_EMULATOR_HOST first.
 */
const admin = require("firebase-admin");
const readline = require("readline");

function arg(name) {
  const i = process.argv.indexOf(`--${name}`);
  return i > -1 ? process.argv[i + 1] : undefined;
}
const flag = (name) => process.argv.includes(`--${name}`);

async function confirm(question) {
  const rl = readline.createInterface({ input: process.stdin, output: process.stdout });
  const answer = await new Promise((r) => rl.question(question, r));
  rl.close();
  return answer.trim() === "yes";
}

(async () => {
  const projectId = arg("project");
  const email = (arg("email") || "").trim().toLowerCase();
  if (!projectId || !email) {
    console.error("Usage: node bootstrap-admin.js --project <id> --email <email> [--add-another] [--yes]");
    process.exit(1);
  }
  admin.initializeApp({ projectId });
  const db = admin.firestore();
  const emulator = !!process.env.FIRESTORE_EMULATOR_HOST;

  let user;
  try {
    user = await admin.auth().getUserByEmail(email);
  } catch {
    console.error(`No Firebase Auth user with email ${email}. Create it in Authentication first.`);
    process.exit(1);
  }
  if (!user.emailVerified && !emulator) {
    console.warn("WARNING: this email is not verified. Make sure you control this account.");
  }

  const existing = await db.collection("admins").limit(1).get();
  if (!existing.empty && !flag("add-another")) {
    console.error("An admin already exists. Use --add-another only if you intend to add one more.");
    process.exit(1);
  }

  console.log(`Project : ${projectId}${emulator ? " (EMULATOR)" : ""}`);
  console.log(`New admin: ${email}  uid=${user.uid}`);
  if (!emulator && !flag("yes") && !(await confirm('Type "yes" to grant full admin access to this account: '))) {
    console.log("Aborted.");
    process.exit(1);
  }

  await db.collection("admins").doc(user.uid).set({
    email,
    role: existing.empty ? "owner" : "admin",
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  const planRef = db.collection("subscriptionPlans").doc("monthly");
  if (!(await planRef.get()).exists) {
    await planRef.set({
      name: "Professional Monthly", price: 0, currency: "JOD", durationDays: 30,
      active: false, paymentInstructions: "",
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    console.log("Created subscriptionPlans/monthly (inactive). Set the price from the dashboard.");
  }
  console.log("Done. Sign in to the admin dashboard with this account.");
})().catch((e) => { console.error(e); process.exit(1); });
