"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const admin = require("firebase-admin");

if (!admin.apps.length) {
  admin.initializeApp({ projectId: "rdx-managed-users-test" });
}

const { _private } = require("./managedUsers");

test("disabling a managed account revokes sessions and marks its profile", async () => {
  const calls = [];
  const auth = {
    async updateUser(uid, data) {
      calls.push(["updateUser", uid, data]);
    },
    async revokeRefreshTokens(uid) {
      calls.push(["revokeRefreshTokens", uid]);
    },
  };
  const profileRef = {
    async set(data, options) {
      calls.push(["profile.set", data, options]);
    },
  };

  await _private.disableAccount(
    "staff-uid",
    "admin-uid",
    auth,
    profileRef,
    "server-time"
  );

  assert.deepEqual(calls, [
    ["updateUser", "staff-uid", { disabled: true }],
    ["revokeRefreshTokens", "staff-uid"],
    [
      "profile.set",
      {
        disabled: true,
        updated_at: "server-time",
        updated_by: "admin-uid",
      },
      { merge: true },
    ],
  ]);
});

test("enabling a managed account restores sign-in and marks its profile", async () => {
  const calls = [];
  const auth = {
    async updateUser(uid, data) {
      calls.push(["updateUser", uid, data]);
    },
  };
  const profileRef = {
    async set(data, options) {
      calls.push(["profile.set", data, options]);
    },
  };

  await _private.enableAccount(
    "staff-uid",
    "admin-uid",
    auth,
    profileRef,
    "server-time"
  );

  assert.deepEqual(calls, [
    ["updateUser", "staff-uid", { disabled: false }],
    [
      "profile.set",
      {
        disabled: false,
        updated_at: "server-time",
        updated_by: "admin-uid",
      },
      { merge: true },
    ],
  ]);
});

test("deleting a managed account removes its Auth identity and profile", async () => {
  const calls = [];
  const auth = {
    async deleteUser(uid) {
      calls.push(["deleteUser", uid]);
    },
  };
  const profileRef = {
    async delete() {
      calls.push(["profile.delete"]);
    },
  };

  await _private.deleteAccount("staff-uid", auth, profileRef);

  assert.deepEqual(calls, [
    ["deleteUser", "staff-uid"],
    ["profile.delete"],
  ]);
});

test("only managed accounts can be changed through managed user actions", () => {
  assert.doesNotThrow(() =>
    _private.requireManagedAccount({ customClaims: { role: "admin" } })
  );
  assert.doesNotThrow(() =>
    _private.requireManagedAccount({ customClaims: { role: "staff" } })
  );
  assert.throws(
    () => _private.requireManagedAccount({ customClaims: { role: "customer" } }),
    (error) => error.code === "failed-precondition"
  );
});

test("user changes require recent phone authentication", () => {
  const nowSeconds = 1_800_000_000;
  const recentPhoneAuth = {
    auth: {
      token: {
        auth_time: nowSeconds - 60,
        firebase: { sign_in_provider: "phone" },
      },
    },
  };

  assert.doesNotThrow(() =>
    _private.requireRecentAuthentication(
      recentPhoneAuth,
      nowSeconds
    )
  );
  assert.throws(
    () =>
      _private.requireRecentAuthentication(
        {
          auth: {
            token: {
              auth_time: nowSeconds - 301,
              firebase: { sign_in_provider: "phone" },
            },
          },
        },
        nowSeconds
      ),
    (error) => error.code === "failed-precondition"
  );
  assert.throws(
    () =>
      _private.requireRecentAuthentication({ auth: { token: {} } }, nowSeconds),
    (error) => error.code === "failed-precondition"
  );
  assert.throws(
    () =>
      _private.requireRecentAuthentication(
        {
          auth: {
            token: {
              auth_time: nowSeconds - 10,
              firebase: { sign_in_provider: "password" },
            },
          },
        },
        nowSeconds
      ),
    (error) => error.code === "failed-precondition"
  );
});

test("phone numbers must be valid E.164 values", () => {
  assert.equal(_private.validPhoneNumber("+919876543210"), true);
  assert.equal(_private.validPhoneNumber("9876543210"), false);
  assert.equal(_private.validPhoneNumber("+0123456789"), false);
});
