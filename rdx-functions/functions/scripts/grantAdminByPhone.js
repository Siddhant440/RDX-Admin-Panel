"use strict";

const admin = require("firebase-admin");

function parseArgs(args) {
  const options = { confirmed: false };

  for (let index = 0; index < args.length; index += 1) {
    const arg = args[index];
    if (arg === "--help") {
      return { help: true };
    }
    if (arg === "--confirm") {
      options.confirmed = true;
      continue;
    }
    if (arg === "--project" || arg === "--phone") {
      const value = args[index + 1];
      if (!value || value.startsWith("--")) {
        throw new Error(`Missing value for ${arg}.`);
      }
      options[arg === "--project" ? "projectId" : "phoneNumber"] = value;
      index += 1;
      continue;
    }
    throw new Error(`Unknown option: ${arg}`);
  }

  return options;
}

function printUsage() {
  console.log(
    "Usage: node scripts/grantAdminByPhone.js " +
      "--project <firebase-project-id> --phone <E.164-phone> --confirm"
  );
  console.log(
    "Requires Application Default Credentials with Firebase Auth and Firestore admin access."
  );
}

async function grantAdmin({ projectId, phoneNumber }) {
  const app = admin.initializeApp({
    credential: admin.credential.applicationDefault(),
    projectId,
  });

  try {
    const auth = admin.auth(app);
    const user = await auth.getUserByPhoneNumber(phoneNumber);

    await auth.setCustomUserClaims(user.uid, {
      ...(user.customClaims || {}),
      role: "admin",
    });

    try {
      await admin.firestore(app).collection("staff_profiles").doc(user.uid).set(
        {
          phone_number: user.phoneNumber || phoneNumber,
          email: user.email || null,
          display_name: user.displayName || null,
          role: "admin",
          updated_at: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      );
    } catch (error) {
      throw new Error(
        `Admin claim was assigned, but the staff profile update failed: ${error.message}`
      );
    }

    console.log(
      `Admin role assigned to Firebase user ${user.uid} in project ${projectId}.`
    );
    console.log("Sign out and sign in again to refresh the user's ID token.");
  } finally {
    await app.delete();
  }
}

async function main() {
  const options = parseArgs(process.argv.slice(2));
  if (options.help) {
    printUsage();
    return;
  }

  if (!options.projectId) {
    throw new Error("--project is required.");
  }
  if (!options.phoneNumber || !/^\+[1-9]\d{9,14}$/.test(options.phoneNumber)) {
    throw new Error("--phone must be a valid E.164 number, such as +919876543210.");
  }
  if (!options.confirmed) {
    throw new Error("Pass --confirm to grant the admin role.");
  }

  await grantAdmin(options);
}

if (require.main === module) {
  main().catch((error) => {
    console.error(`Admin role assignment failed: ${error.message}`);
    process.exitCode = 1;
  });
}
