"use strict";

const assert = require("node:assert/strict");
const test = require("node:test");
const { normalizePhoneNumber, setAdminByPhoneNumber } = require("./setAdmin.cjs");

function createAdminSdk(user) {
  const state = {
    appOptions: null,
    customClaims: null,
    profile: null,
    profileOptions: null,
  };
  const auth = {
    listUsers: async () => ({ users: [] }),
    getUserByPhoneNumber: async (phoneNumber) => {
      state.lookupPhoneNumber = phoneNumber;
      return user;
    },
    createUser: async (newUser) => {
      state.createdUser = newUser;
      return { ...newUser, uid: "created-uid" };
    },
    setCustomUserClaims: async (uid, customClaims) => {
      state.claimUid = uid;
      state.customClaims = customClaims;
    },
  };
  const firestore = () => ({
    collection: (name) => ({
      doc: (uid) => ({
        set: async (profile, options) => {
          state.profileCollection = name;
          state.profileUid = uid;
          state.profile = profile;
          state.profileOptions = options;
        },
      }),
    }),
  });
  firestore.FieldValue = { serverTimestamp: () => "server-time" };

  return {
    state,
    sdk: {
      apps: [],
      credential: { applicationDefault: () => "application-default" },
      initializeApp(options) {
        state.appOptions = options;
        this.apps.push({ options });
      },
      auth: () => auth,
      firestore,
    },
  };
}

test("normalizes the app's 10-digit mobile input to its +91 Auth number", () => {
  assert.equal(normalizePhoneNumber("9876543210"), "+919876543210");
  assert.equal(normalizePhoneNumber("+919876543210"), "+919876543210");
  assert.throws(() => normalizePhoneNumber("+14155552671"), /10-digit mobile/);
});

test("validates the phone before initializing Firebase", async () => {
  const { sdk } = createAdminSdk({});

  await assert.rejects(
    setAdminByPhoneNumber("5551234", {
      adminSdk: sdk,
      projectId: "test-project",
    }),
    /10-digit mobile/
  );
  assert.equal(sdk.apps.length, 0);
});

test("promotes an existing phone account and updates its staff profile", async () => {
  const user = {
    uid: "staff-uid",
    phoneNumber: "+919876543210",
    customClaims: { location: "north" },
  };
  const { sdk, state } = createAdminSdk(user);

  const result = await setAdminByPhoneNumber("9876543210", {
    adminSdk: sdk,
    projectId: "test-project",
  });

  assert.deepEqual(result, {
    uid: "staff-uid",
    phoneNumber: "+919876543210",
    created: false,
    alreadyAdmin: false,
  });
  assert.deepEqual(state.appOptions, {
    credential: "application-default",
    projectId: "test-project",
  });
  assert.equal(state.lookupPhoneNumber, "+919876543210");
  assert.equal(state.claimUid, user.uid);
  assert.deepEqual(state.customClaims, { location: "north", role: "admin" });
  assert.equal(state.profileCollection, "staff_profiles");
  assert.equal(state.profileUid, user.uid);
  assert.deepEqual(state.profile, {
    phone_number: "+919876543210",
    role: "admin",
    updated_at: "server-time",
  });
  assert.deepEqual(state.profileOptions, { merge: true });
});

test("creates a phone-only account when bootstrapping the first admin", async () => {
  const error = new Error("User not found");
  error.code = "auth/user-not-found";
  const user = {
    uid: "new-admin-uid",
    phoneNumber: "+919876543210",
    customClaims: {},
  };
  const { sdk, state } = createAdminSdk(user);
  const auth = sdk.auth();
  auth.getUserByPhoneNumber = async () => {
    throw error;
  };

  const result = await setAdminByPhoneNumber("9876543210", {
    adminSdk: sdk,
    projectId: "test-project",
  });

  assert.deepEqual(state.createdUser, { phoneNumber: "+919876543210" });
  assert.deepEqual(result, {
    uid: "created-uid",
    phoneNumber: "+919876543210",
    created: true,
    alreadyAdmin: false,
  });
  assert.deepEqual(state.customClaims, { role: "admin" });
});

test("allows a safe rerun for the existing admin number", async () => {
  const user = {
    uid: "admin-uid",
    phoneNumber: "+919876543210",
    customClaims: { role: "admin" },
  };
  const { sdk, state } = createAdminSdk(user);
  sdk.auth().listUsers = async () => ({ users: [user] });

  const result = await setAdminByPhoneNumber("9876543210", {
    adminSdk: sdk,
    projectId: "test-project",
  });

  assert.equal(result.alreadyAdmin, true);
  assert.equal(state.customClaims, null);
});

test("refuses bootstrap if a different admin already exists", async () => {
  const { sdk, state } = createAdminSdk({});
  const missingUser = new Error("User not found");
  missingUser.code = "auth/user-not-found";
  sdk.auth().getUserByPhoneNumber = async () => {
    throw missingUser;
  };
  sdk.auth().listUsers = async () => ({
    users: [{
      uid: "existing-admin",
      phoneNumber: "+919999999999",
      customClaims: { role: "admin" },
    }],
  });

  await assert.rejects(
    setAdminByPhoneNumber("9876543210", {
      adminSdk: sdk,
      projectId: "test-project",
    }),
    /An admin already exists for \+919999999999/
  );
  assert.equal(state.lookupPhoneNumber, undefined);
  assert.equal(state.createdUser, undefined);
});
