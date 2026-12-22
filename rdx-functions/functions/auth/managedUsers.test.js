"use strict";

const assert = require("node:assert/strict");
const test = require("node:test");
const admin = require("firebase-admin");

admin.initializeApp({ projectId: "rdx-managed-users-test" });
const auth = admin.auth();
const db = admin.firestore();
const { bootstrapAdmin, deleteManagedUser } = require("./managedUsers");

function adminContext(uid = "admin-1") {
  return { auth: { uid, token: { role: "admin" } } };
}

function mockProfileDeletion(t) {
  const deleted = [];
  t.mock.method(db, "collection", (name) => ({
    doc: (uid) => ({
      delete: async () => deleted.push(`${name}/${uid}`),
    }),
  }));
  return deleted;
}

test("requires an admin caller", async () => {
  await assert.rejects(
    deleteManagedUser.run(
      { uid: "staff-1" },
      { auth: { uid: "staff-1", token: { role: "staff" } } }
    ),
    { code: "permission-denied" }
  );
});

test("reports a missing Auth account as a not-found callable error", async (t) => {
  const previousAllowlist = process.env.ADMIN_BOOTSTRAP_EMAILS;
  process.env.ADMIN_BOOTSTRAP_EMAILS = "admin@example.com";
  t.after(() => {
    if (previousAllowlist === undefined) {
      delete process.env.ADMIN_BOOTSTRAP_EMAILS;
    } else {
      process.env.ADMIN_BOOTSTRAP_EMAILS = previousAllowlist;
    }
  });
  t.mock.method(auth, "getUser", async () => {
    const error = new Error("Missing Firebase Auth user");
    error.code = "auth/user-not-found";
    throw error;
  });

  await assert.rejects(
    bootstrapAdmin.run({}, {
      auth: {
        uid: "missing-user",
        token: { email: "admin@example.com" },
      },
    }),
    (error) =>
      error.code === "not-found" &&
      error.details.reason === "account-not-found"
  );
});

test("prevents an admin from deleting their own account", async () => {
  await assert.rejects(
    deleteManagedUser.run({ uid: "admin-1" }, adminContext()),
    { code: "failed-precondition" }
  );
});

test("prevents deleting the last admin", async (t) => {
  mockProfileDeletion(t);
  t.mock.method(auth, "getUser", async (uid) => ({
    uid,
    customClaims: { role: "admin" },
  }));
  t.mock.method(auth, "listUsers", async () => ({
    users: [{ uid: "admin-2", customClaims: { role: "admin" } }],
  }));
  const deleteUser = t.mock.method(auth, "deleteUser", async () => {});

  await assert.rejects(
    deleteManagedUser.run({ uid: "admin-2" }, adminContext()),
    { code: "failed-precondition" }
  );
  assert.equal(deleteUser.mock.callCount(), 0);
});

test("deletes the Auth account and staff profile", async (t) => {
  const deletedProfiles = mockProfileDeletion(t);
  t.mock.method(auth, "getUser", async (uid) => ({
    uid,
    customClaims: { role: "staff" },
  }));
  const deletedAccounts = [];
  t.mock.method(auth, "deleteUser", async (uid) => deletedAccounts.push(uid));

  const result = await deleteManagedUser.run(
    { uid: "staff-1" },
    adminContext()
  );

  assert.deepEqual(result, { ok: true, uid: "staff-1" });
  assert.deepEqual(deletedAccounts, ["staff-1"]);
  assert.deepEqual(deletedProfiles, ["staff_profiles/staff-1"]);
});
