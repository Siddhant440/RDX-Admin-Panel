"use strict";

const fs = require("node:fs");
const path = require("node:path");
const admin = require("firebase-admin");

const INDIAN_MOBILE_NUMBER = /^\d{10}$/;
const E164_INDIAN_MOBILE_NUMBER = /^\+91\d{10}$/;

function normalizePhoneNumber(phoneNumber) {
  const input = String(phoneNumber || "").trim();
  if (INDIAN_MOBILE_NUMBER.test(input)) return `+91${input}`;
  if (E164_INDIAN_MOBILE_NUMBER.test(input)) return input;
  throw new Error(
    "Enter the 10-digit mobile number used at login, optionally prefixed with +91."
  );
}

function resolveProjectId() {
  const configPath = path.resolve(__dirname, "..", "..", ".firebaserc");
  const config = JSON.parse(fs.readFileSync(configPath, "utf8"));
  const projectId = config.projects && config.projects.default;
  if (typeof projectId !== "string" || !projectId.trim()) {
    throw new Error("The default Firebase project is missing from .firebaserc.");
  }
  return projectId.trim();
}

async function setAdminByPhoneNumber(
  phoneNumber,
  { adminSdk = admin, projectId = resolveProjectId() } = {}
) {
  const normalizedPhoneNumber = normalizePhoneNumber(phoneNumber);

  if (adminSdk.apps.length === 0) {
    adminSdk.initializeApp({
      credential: adminSdk.credential.applicationDefault(),
      projectId,
    });
  }

  const auth = adminSdk.auth();
  const existingAdmins = [];
  let pageToken;
  do {
    const page = await auth.listUsers(1000, pageToken);
    existingAdmins.push(
      ...page.users.filter((user) => user.customClaims?.role === "admin")
    );
    pageToken = page.pageToken;
  } while (pageToken);

  let user;
  let created = false;
  try {
    user = await auth.getUserByPhoneNumber(normalizedPhoneNumber);
  } catch (error) {
    if (error.code !== "auth/user-not-found") throw error;
    if (existingAdmins.length > 0) {
      const adminNumbers = existingAdmins
        .map((adminUser) => adminUser.phoneNumber || "(phone not set)")
        .join(", ");
      throw new Error(
        `An admin already exists for ${adminNumbers}. Use that account to manage roles.`
      );
    }
    user = await auth.createUser({ phoneNumber: normalizedPhoneNumber });
    created = true;
  }

  const isAlreadyAdmin = user.customClaims?.role === "admin";
  const otherAdmins = existingAdmins.filter(
    (adminUser) => adminUser.uid !== user.uid
  );
  if (!isAlreadyAdmin && otherAdmins.length > 0) {
    const adminNumbers = otherAdmins
      .map((adminUser) => adminUser.phoneNumber || "(phone not set)")
      .join(", ");
    throw new Error(
      `An admin already exists for ${adminNumbers}. Use that account to manage roles.`
    );
  }

  await adminSdk
    .firestore()
    .collection("staff_profiles")
    .doc(user.uid)
    .set(
      {
        phone_number: user.phoneNumber || normalizedPhoneNumber,
        role: "admin",
        updated_at: adminSdk.firestore.FieldValue.serverTimestamp(),
      },
      { merge: true }
    );

  if (!isAlreadyAdmin) {
    await auth.setCustomUserClaims(user.uid, {
      ...(user.customClaims || {}),
      role: "admin",
    });
  }

  return {
    uid: user.uid,
    phoneNumber: user.phoneNumber || normalizedPhoneNumber,
    created,
    alreadyAdmin: isAlreadyAdmin,
  };
}

async function main() {
  const phoneNumber = process.argv[2];
  if (!phoneNumber) {
    throw new Error("Usage: node auth/setAdmin.cjs <10-digit-mobile-number>");
  }

  const result = await setAdminByPhoneNumber(phoneNumber);
  const action = result.created
    ? "created and promoted"
    : result.alreadyAdmin
      ? "already has admin access"
      : "promoted";
  console.log(`Firebase Auth account ${action} for ${result.phoneNumber}.`);
}

if (require.main === module) {
  main().catch((error) => {
    console.error(`Failed to grant admin role: ${error.message}`);
    process.exitCode = 1;
  });
}

module.exports = { normalizePhoneNumber, setAdminByPhoneNumber };
