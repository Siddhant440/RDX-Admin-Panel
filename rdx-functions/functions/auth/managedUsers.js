/**
 * managedUsers.js — Restaurant app user provisioning (SERVER ONLY)
 *
 * Auth custom claim `role`:
 *   "admin" — full management
 *   "staff" — day-to-day worker role (NOT a group that includes admins)
 *
 * Claims are set exclusively via Firebase Admin SDK in this file.
 * The Flutter client never imports firebase-admin and cannot set claims.
 *
 * Callables (requireAdmin except bootstrapAdmin):
 *   bootstrapAdmin      — allowlisted first admin only (env ADMIN_BOOTSTRAP_PHONES)
 *   listManagedUsers
 *   setUserRole
 *   createManagedUser
 *   disableManagedUser
 *   enableManagedUser
 *   deleteManagedUser
 */

"use strict";

const functions = require("firebase-functions");
const logger = require("firebase-functions/logger");
const admin = require("firebase-admin");
const { requireAdmin, requireAuth } = require("./roles");

const db = admin.firestore();

function bootstrapPhones() {
  return new Set(
    (process.env.ADMIN_BOOTSTRAP_PHONES || "")
      .split(",")
      .map((phoneNumber) => phoneNumber.trim())
      .filter(Boolean)
  );
}

function validPhoneNumber(phoneNumber) {
  return /^\+[1-9]\d{9,14}$/.test(phoneNumber);
}

async function hasOtherAdmin(excludedUid) {
  let pageToken;
  do {
    const page = await admin.auth().listUsers(1000, pageToken);
    if (
      page.users.some(
        (user) =>
          user.uid !== excludedUid && user.customClaims?.role === "admin"
      )
    ) {
      return true;
    }
    pageToken = page.pageToken;
  } while (pageToken);
  return false;
}

async function disableAccount(uid, callerUid, auth, profileRef, updatedAt) {
  await auth.updateUser(uid, { disabled: true });
  await auth.revokeRefreshTokens(uid);
  await profileRef.set(
    {
      disabled: true,
      updated_at: updatedAt,
      updated_by: callerUid,
    },
    { merge: true }
  );
}

async function enableAccount(uid, callerUid, auth, profileRef, updatedAt) {
  await auth.updateUser(uid, { disabled: false });
  await profileRef.set(
    {
      disabled: false,
      updated_at: updatedAt,
      updated_by: callerUid,
    },
    { merge: true }
  );
}

async function deleteAccount(uid, auth, profileRef) {
  await auth.deleteUser(uid);
  await profileRef.delete();
}

function requireManagedAccount(user) {
  if (!["admin", "staff"].includes(user.customClaims?.role)) {
    throw new functions.https.HttpsError(
      "failed-precondition",
      "Only managed admin or staff accounts can be changed here."
    );
  }
}

function requireRecentAuthentication(
  context,
  nowSeconds = Math.floor(Date.now() / 1000)
) {
  const authTime = Number(context?.auth?.token?.auth_time);
  const signInProvider = context?.auth?.token?.firebase?.sign_in_provider;
  const ageSeconds = nowSeconds - authTime;
  if (
    signInProvider !== "phone" ||
    !Number.isInteger(authTime) ||
    ageSeconds < -60 ||
    ageSeconds > 5 * 60
  ) {
    throw new functions.https.HttpsError(
      "failed-precondition",
      "Verify your phone number with an OTP before changing user accounts."
    );
  }
}

/**
 * Promote signed-in user only if phone is on ADMIN_BOOTSTRAP_PHONES.
 * (Functions environment — not present in the app binary).
 */
// APP: ADMIN APP — allowlisted first-admin account bootstrap.
const bootstrapAdmin = functions
  .region("us-central1")
  .https.onCall(async (_data, context) => {
    const uid = requireAuth(context);
    const allowedPhones = bootstrapPhones();
    if (allowedPhones.size === 0) {
      throw new functions.https.HttpsError(
        "failed-precondition",
        "Admin bootstrap is not configured for phone authentication."
      );
    }

    const phoneNumber = String(context.auth.token.phone_number || "").trim();

    if (!phoneNumber || !allowedPhones.has(phoneNumber)) {
      throw new functions.https.HttpsError(
        "permission-denied",
        "This phone number is not authorized for admin setup."
      );
    }

    const user = await admin.auth().getUser(uid);
    if ((user.phoneNumber || "").trim() !== phoneNumber) {
      throw new functions.https.HttpsError(
        "permission-denied",
        "The signed-in phone number could not be verified."
      );
    }

    await admin.auth().setCustomUserClaims(uid, {
      ...(user.customClaims || {}),
      role: "admin",
    });
    await db.collection("staff_profiles").doc(uid).set(
      {
        phone_number: phoneNumber,
        email: user.email || null,
        display_name: user.displayName || null,
        role: "admin",
        updated_at: admin.firestore.FieldValue.serverTimestamp(),
      },
      { merge: true }
    );

    return { ok: true, uid, role: "admin" };
  });

/**
 * Lists Auth users that have role claim admin | staff.
 */
// APP: ADMIN APP — list provisioned admin and staff accounts.
const listManagedUsers = functions
  .region("us-central1")
  .https.onCall(async (data, context) => {
    requireAdmin(context);

    const limit = Math.min(
      Math.max(Number((data && data.limit) || 100) || 100, 1),
      1000
    );
    const pageToken =
      data && data.pageToken ? String(data.pageToken) : undefined;

    const page = await admin.auth().listUsers(limit, pageToken);
    const users = [];

    for (const user of page.users) {
      const role = (user.customClaims && user.customClaims.role) || null;
      if (role !== "admin" && role !== "staff") continue;

      users.push({
        uid: user.uid,
        email: user.email || "",
        phone_number: user.phoneNumber || "",
        display_name: user.displayName || null,
        role,
        disabled: !!user.disabled,
        created_at:
          user.metadata && user.metadata.creationTime
            ? user.metadata.creationTime
            : null,
      });
    }

    return {
      users,
      nextPageToken: page.pageToken || null,
    };
  });

/**
 * data: { uid: string, role: "admin" | "staff" }
 */
// APP: ADMIN APP — change a managed user's admin/staff role.
const setUserRole = functions
  .region("us-central1")
  .https.onCall(async (data, context) => {
    const { uid: callerUid } = requireAdmin(context);
    requireRecentAuthentication(context);

    const uid = String((data && data.uid) || "").trim();
    const role = String((data && data.role) || "")
      .trim()
      .toLowerCase();

    if (!uid) {
      throw new functions.https.HttpsError(
        "invalid-argument",
        "uid is required."
      );
    }
    if (role !== "admin" && role !== "staff") {
      throw new functions.https.HttpsError(
        "invalid-argument",
        'role must be "admin" or "staff".'
      );
    }

    if (uid === callerUid && role !== "admin") {
      throw new functions.https.HttpsError(
        "failed-precondition",
        "You cannot remove your own admin role."
      );
    }

    const target = await admin.auth().getUser(uid);
    requireManagedAccount(target);
    if (
      target.customClaims?.role === "admin" &&
      role === "staff" &&
      !(await hasOtherAdmin(uid))
    ) {
      throw new functions.https.HttpsError(
        "failed-precondition",
        "At least one admin account must remain."
      );
    }

    await admin.auth().setCustomUserClaims(uid, {
      ...(target.customClaims || {}),
      role,
    });

    await db
      .collection("staff_profiles")
      .doc(uid)
      .set(
        {
          email: (target.email || "").toLowerCase() || null,
          phone_number: target.phoneNumber || null,
          display_name: target.displayName || null,
          role,
          updated_at: admin.firestore.FieldValue.serverTimestamp(),
          updated_by: callerUid,
        },
        { merge: true }
      );

    logger.info("setUserRole", { targetUid: uid, role, by: callerUid });
    return { ok: true, uid, role };
  });

/**
 * data: { uid, phoneNumber, displayName, role: "admin"|"staff" }
 */
// APP: ADMIN APP — update a managed user's account details and role.
const updateManagedUser = functions
  .region("us-central1")
  .https.onCall(async (data, context) => {
    const { uid: callerUid } = requireAdmin(context);
    requireRecentAuthentication(context);
    const uid = String((data && data.uid) || "").trim();
    const phoneNumber = String((data && data.phoneNumber) || "").trim();
    const displayName = String((data && data.displayName) || "").trim();
    const role = String((data && data.role) || "")
      .trim()
      .toLowerCase();

    if (!uid) {
      throw new functions.https.HttpsError(
        "invalid-argument",
        "uid is required."
      );
    }
    if (!validPhoneNumber(phoneNumber)) {
      throw new functions.https.HttpsError(
        "invalid-argument",
        "A valid phone number in E.164 format is required."
      );
    }
    if (displayName.length > 40) {
      throw new functions.https.HttpsError(
        "invalid-argument",
        "Display name must be 40 characters or fewer."
      );
    }
    if (role !== "admin" && role !== "staff") {
      throw new functions.https.HttpsError(
        "invalid-argument",
        'role must be "admin" or "staff".'
      );
    }
    if (uid === callerUid && role !== "admin") {
      throw new functions.https.HttpsError(
        "failed-precondition",
        "You cannot remove your own admin role."
      );
    }

    const target = await admin.auth().getUser(uid);
    requireManagedAccount(target);
    if (
      target.customClaims?.role === "admin" &&
      role === "staff" &&
      !(await hasOtherAdmin(uid))
    ) {
      throw new functions.https.HttpsError(
        "failed-precondition",
        "At least one admin account must remain."
      );
    }

    await admin.auth().updateUser(uid, {
      phoneNumber,
      displayName: displayName || null,
    });

    if (target.customClaims?.role !== role) {
      await admin.auth().setCustomUserClaims(uid, {
        ...(target.customClaims || {}),
        role,
      });
    }

    await db.collection("staff_profiles").doc(uid).set(
      {
        phone_number: phoneNumber,
        email: target.email || null,
        display_name: displayName || null,
        role,
        updated_at: admin.firestore.FieldValue.serverTimestamp(),
        updated_by: callerUid,
      },
      { merge: true }
    );

    logger.info("updateManagedUser", { targetUid: uid, role, by: callerUid });
    return { ok: true, uid, phoneNumber, displayName, role };
  });

/**
 * data: { phoneNumber, displayName?, role?: "admin"|"staff" }
 */
// APP: ADMIN APP — provision restaurant admin/staff accounts.
const createManagedUser = functions
  .region("us-central1")
  .https.onCall(async (data, context) => {
    const { uid: callerUid } = requireAdmin(context);
    requireRecentAuthentication(context);

    const phoneNumber = String((data && data.phoneNumber) || "").trim();
    const displayName = String((data && data.displayName) || "").trim();
    const role = String((data && data.role) || "staff")
      .trim()
      .toLowerCase();

    if (!validPhoneNumber(phoneNumber)) {
      throw new functions.https.HttpsError(
        "invalid-argument",
        "A valid phone number in E.164 format is required."
      );
    }
    if (role !== "admin" && role !== "staff") {
      throw new functions.https.HttpsError(
        "invalid-argument",
        'role must be "admin" or "staff".'
      );
    }

    let userRecord;
    try {
      userRecord = await admin.auth().createUser({
        phoneNumber,
        displayName: displayName || undefined,
        disabled: false,
      });
    } catch (error) {
      if (error.code !== "auth/phone-number-already-exists") throw error;

      userRecord = await admin.auth().getUserByPhoneNumber(phoneNumber);
      if (userRecord.disabled) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          "This mobile number belongs to a disabled Firebase account."
        );
      }
      if (
        userRecord.customClaims?.role === "admin" ||
        userRecord.customClaims?.role === "staff"
      ) {
        throw new functions.https.HttpsError(
          "already-exists",
          "This mobile number already belongs to a managed account."
        );
      }
    }

    await admin.auth().setCustomUserClaims(userRecord.uid, {
      ...(userRecord.customClaims || {}),
      role,
    });

    await db.collection("staff_profiles").doc(userRecord.uid).set({
      phone_number: phoneNumber,
      email: userRecord.email || null,
      display_name: displayName || null,
      role,
      disabled: false,
      created_at: admin.firestore.FieldValue.serverTimestamp(),
      created_by: callerUid,
    });

    return {
      ok: true,
      uid: userRecord.uid,
      phoneNumber,
      role,
    };
  });

/**
 * data: { uid: string }
 */
// APP: ADMIN APP — disable a managed restaurant account.
const disableManagedUser = functions
  .region("us-central1")
  .https.onCall(async (data, context) => {
    const { uid: callerUid } = requireAdmin(context);
    requireRecentAuthentication(context);

    const uid = String((data && data.uid) || "").trim();
    if (!uid) {
      throw new functions.https.HttpsError(
        "invalid-argument",
        "uid is required."
      );
    }
    if (uid === callerUid) {
      throw new functions.https.HttpsError(
        "failed-precondition",
        "You cannot disable your own account."
      );
    }

    const target = await admin.auth().getUser(uid);
    requireManagedAccount(target);
    if (
      target.customClaims?.role === "admin" &&
      !(await hasOtherAdmin(uid))
    ) {
      throw new functions.https.HttpsError(
        "failed-precondition",
        "At least one admin account must remain."
      );
    }

    await disableAccount(
      uid,
      callerUid,
      admin.auth(),
      db.collection("staff_profiles").doc(uid),
      admin.firestore.FieldValue.serverTimestamp()
    );

    return { ok: true, uid, disabled: true };
  });

// APP: ADMIN APP — re-enable a disabled managed restaurant account.
const enableManagedUser = functions
  .region("us-central1")
  .https.onCall(async (data, context) => {
    const { uid: callerUid } = requireAdmin(context);
    requireRecentAuthentication(context);

    const uid = String((data && data.uid) || "").trim();
    if (!uid) {
      throw new functions.https.HttpsError(
        "invalid-argument",
        "uid is required."
      );
    }
    if (uid === callerUid) {
      throw new functions.https.HttpsError(
        "failed-precondition",
        "You cannot enable your own account."
      );
    }

    const target = await admin.auth().getUser(uid);
    requireManagedAccount(target);
    await enableAccount(
      uid,
      callerUid,
      admin.auth(),
      db.collection("staff_profiles").doc(uid),
      admin.firestore.FieldValue.serverTimestamp()
    );

    logger.info("enableManagedUser", { targetUid: uid, by: callerUid });
    return { ok: true, uid, disabled: false };
  });

// APP: ADMIN APP — permanently remove a managed account, preserving history.
const deleteManagedUser = functions
  .region("us-central1")
  .https.onCall(async (data, context) => {
    const { uid: callerUid } = requireAdmin(context);
    requireRecentAuthentication(context);

    const uid = String((data && data.uid) || "").trim();
    if (!uid) {
      throw new functions.https.HttpsError(
        "invalid-argument",
        "uid is required."
      );
    }
    if (uid === callerUid) {
      throw new functions.https.HttpsError(
        "failed-precondition",
        "You cannot delete your own account."
      );
    }

    const target = await admin.auth().getUser(uid);
    requireManagedAccount(target);
    if (
      target.customClaims?.role === "admin" &&
      !(await hasOtherAdmin(uid))
    ) {
      throw new functions.https.HttpsError(
        "failed-precondition",
        "At least one admin account must remain."
      );
    }

    await deleteAccount(
      uid,
      admin.auth(),
      db.collection("staff_profiles").doc(uid)
    );

    logger.info("deleteManagedUser", {
      targetUid: uid,
      role: target.customClaims.role,
      by: callerUid,
    });
    return { ok: true, uid, deleted: true };
  });

module.exports = {
  bootstrapAdmin,
  listManagedUsers,
  setUserRole,
  updateManagedUser,
  createManagedUser,
  disableManagedUser,
  enableManagedUser,
  deleteManagedUser,
  _private: {
    disableAccount,
    enableAccount,
    deleteAccount,
    requireManagedAccount,
    requireRecentAuthentication,
    validPhoneNumber,
  },
};
