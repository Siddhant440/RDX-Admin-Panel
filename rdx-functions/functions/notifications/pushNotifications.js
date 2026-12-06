"use strict";

const functions = require("firebase-functions");
const admin = require("firebase-admin");
const { requireAdmin } = require("../auth/roles");
const {
  ADMIN_TOPIC,
  ORDER_DECISION_WINDOW_MS,
  createFcmMessage,
} = require("./notificationPolicy");

const db = admin.firestore();
const MAX_DELIVERY_ATTEMPTS = 3;
const SENDING_LEASE_MS = 5 * 60 * 1000;

function cleanText(value) {
  return typeof value === "string" ? value.trim() : "";
}

function alreadyExists(error) {
  return error.code === 6 || error.code === "already-exists";
}

function isDue(data, now = Date.now()) {
  if (data.scheduled !== true) return true;
  const scheduledAt = data.scheduled_at;
  if (!scheduledAt) return false;
  const scheduledDate = typeof scheduledAt.toDate === "function"
    ? scheduledAt.toDate()
    : new Date(scheduledAt);
  return !Number.isNaN(scheduledDate.getTime()) &&
    scheduledDate.getTime() <= now;
}

async function deliverNotification(notificationRef, topic, options = {}) {
  const sendNow = options.sendNow === true;
  const claim = await db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(notificationRef);
    if (!snapshot.exists) return null;

    const notification = snapshot.data() || {};
    if (
      notification.delivery_status === "sent" ||
      (!sendNow && !isDue(notification))
    ) {
      return null;
    }

    if (
      sendNow &&
      (notification.source !== "admin" ||
        (notification.audience != null &&
          notification.audience !== "allApp") ||
        (notification.category != null &&
          notification.category !== "broadcast") ||
        notification.scheduled !== true ||
        notification.sent_at != null ||
        !notification.scheduled_at)
    ) {
      throw new functions.https.HttpsError(
        "failed-precondition",
        "This notification is no longer scheduled."
      );
    }

    const attempts = sendNow
      ? 0
      : Number(notification.delivery_attempts) || 0;
    if (attempts >= MAX_DELIVERY_ATTEMPTS) return null;

    if (notification.delivery_status === "sending") {
      const startedAt = notification.delivery_started_at;
      const startedDate = startedAt && typeof startedAt.toDate === "function"
        ? startedAt.toDate()
        : null;
      if (
        startedDate &&
        Date.now() - startedDate.getTime() < SENDING_LEASE_MS
      ) {
        return null;
      }
    }

    const title = cleanText(sendNow ? options.title : notification.title);
    const message = cleanText(sendNow ? options.message : notification.message);
    if (!title || !message) {
      throw new Error("Notification title and message are required.");
    }

    transaction.update(notificationRef, {
      ...(sendNow
        ? {
            title: cleanText(options.title),
            message: cleanText(options.message),
            audience: "allApp",
            category: "broadcast",
            scheduled: false,
            scheduled_at: null,
          }
        : {}),
      delivery_status: "sending",
      delivery_attempts: attempts + 1,
      delivery_started_at: admin.firestore.FieldValue.serverTimestamp(),
      delivery_error: admin.firestore.FieldValue.delete(),
    });

    return {
      notificationId: notificationRef.id,
      title,
      message,
      category: cleanText(notification.category) || "broadcast",
      topic:
        cleanText(notification.audience) === "admin"
          ? ADMIN_TOPIC
          : undefined,
      scheduledAt: notification.scheduled_at || null,
    };
  });

  if (!claim) return false;

  try {
    const messageId = await admin.messaging().send(
      createFcmMessage({
        ...claim,
        topic: topic || claim.topic || undefined,
      })
    );
    await notificationRef.update({
      delivery_status: "sent",
      sent_at: admin.firestore.FieldValue.serverTimestamp(),
      fcm_message_id: messageId,
      delivery_error: admin.firestore.FieldValue.delete(),
    });
    return true;
  } catch (error) {
    await notificationRef.update({
      delivery_status: "failed",
      delivery_error: String(error.code || error.message || "send-failed")
        .slice(0, 200),
      ...(sendNow
        ? {
            scheduled: true,
            scheduled_at: claim.scheduledAt,
          }
        : {}),
    });
    throw error;
  }
}

async function createAndDeliverNotification({
  eventId,
  title,
  message,
  category,
  sourceId,
  orderTotal,
  orderDecisionExpiresAt,
  audience = "allApp",
  topic,
  updateExisting = false,
}) {
  const notificationRef = db.collection("notifications").doc(eventId);
  const notificationData = {
    title,
    message,
    category,
    source_id: sourceId || null,
    ...(Number.isFinite(Number(orderTotal)) && orderTotal != null
      ? { order_total: Number(orderTotal) }
      : {}),
    ...(category === "order" &&
      audience === "admin" &&
      title === "New app order"
      ? {
          order_decision_expires_at: orderDecisionExpiresAt
            ? admin.firestore.Timestamp.fromDate(orderDecisionExpiresAt)
            : admin.firestore.Timestamp.fromMillis(
                Date.now() + ORDER_DECISION_WINDOW_MS
              ),
        }
      : {}),
    audience,
    created_at: admin.firestore.FieldValue.serverTimestamp(),
    scheduled_at: null,
    sent_at: null,
    recipient_count: 0,
    scheduled: false,
    delivery_status: "pending",
    delivery_attempts: 0,
    source: "automatic",
  };

  if (updateExisting) {
    await db.runTransaction(async (transaction) => {
      const snapshot = await transaction.get(notificationRef);
      if (snapshot.exists) {
        transaction.update(notificationRef, {
          title,
          message,
          category,
          source_id: sourceId || null,
          ...(Number.isFinite(Number(orderTotal)) && orderTotal != null
            ? { order_total: Number(orderTotal) }
            : {}),
        });
      } else {
        transaction.create(notificationRef, notificationData);
      }
    });
  } else {
    try {
      await notificationRef.create(notificationData);
    } catch (error) {
      if (!alreadyExists(error)) throw error;
    }
  }

  await deliverNotification(notificationRef, topic);
}

exports.sendBroadcastNotification = functions
  .region("us-central1")
  .https.onCall(async (data, context) => {
    const { uid } = requireAdmin(context);
    const title = cleanText(data && data.title);
    const message = cleanText(data && data.message);

    if (!title || !message) {
      throw new functions.https.HttpsError(
        "invalid-argument",
        "Both notification title and message are required."
      );
    }
    if (
      Buffer.byteLength(title, "utf8") > 1000 ||
      Buffer.byteLength(message, "utf8") > 3000
    ) {
      throw new functions.https.HttpsError(
        "invalid-argument",
        "The notification title or message is too long."
      );
    }

    const notificationRef = db.collection("notifications").doc();
    await notificationRef.create({
      title,
      message,
      category: "broadcast",
      audience: "allApp",
      created_at: admin.firestore.FieldValue.serverTimestamp(),
      scheduled_at: null,
      sent_at: null,
      recipient_count: 0,
      scheduled: false,
      delivery_status: "pending",
      delivery_attempts: 0,
      source: "admin",
      created_by: uid,
    });

    try {
      await deliverNotification(notificationRef);
      return { id: notificationRef.id, delivery_status: "sent" };
    } catch (error) {
      functions.logger.error("Broadcast notification delivery failed.", {
        notificationId: notificationRef.id,
        errorCode: error.code || "unknown",
      });
      throw new functions.https.HttpsError(
        "internal",
        "The notification could not be sent."
      );
    }
  });

exports.sendScheduledBroadcastNow = functions
  .region("us-central1")
  .https.onCall(async (data, context) => {
    requireAdmin(context);
    const notificationId = cleanText(data && data.notificationId);
    const title = cleanText(data && data.title);
    const message = cleanText(data && data.message);

    if (!notificationId || notificationId.includes("/") || !title || !message) {
      throw new functions.https.HttpsError(
        "invalid-argument",
        "A notification ID, title, and message are required."
      );
    }
    if (
      Buffer.byteLength(title, "utf8") > 1000 ||
      Buffer.byteLength(message, "utf8") > 3000
    ) {
      throw new functions.https.HttpsError(
        "invalid-argument",
        "The notification title or message is too long."
      );
    }

    try {
      const sent = await deliverNotification(
        db.collection("notifications").doc(notificationId),
        undefined,
        { sendNow: true, title, message }
      );
      if (!sent) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          "This notification is already being processed or cannot be sent."
        );
      }
      return { id: notificationId, delivery_status: "sent" };
    } catch (error) {
      if (error instanceof functions.https.HttpsError) throw error;
      functions.logger.error("Scheduled broadcast delivery failed.", {
        notificationId,
        errorCode: error.code || "unknown",
      });
      throw new functions.https.HttpsError(
        "internal",
        "The scheduled notification could not be sent."
      );
    }
  });

exports.processScheduledNotifications = functions
  .region("us-central1")
  .pubsub.schedule("every 1 minutes")
  .onRun(async () => {
    const now = admin.firestore.Timestamp.now();
    const due = await db.collection("notifications")
      .where("scheduled", "==", true)
      .where("sent_at", "==", null)
      .where("scheduled_at", "<=", now)
      .limit(100)
      .get();

    const retryStatuses = ["pending", "failed", "sending"];
    const retrySnapshots = await Promise.all(
      retryStatuses.map((status) =>
        db.collection("notifications")
          .where("delivery_status", "==", status)
          .limit(100)
          .get()
      )
    );

    const documents = new Map();
    for (const snapshot of [due, ...retrySnapshots]) {
      for (const doc of snapshot.docs) documents.set(doc.id, doc.ref);
    }

    await Promise.all(
      [...documents.values()].map(async (ref) => {
        try {
          await deliverNotification(ref);
        } catch (error) {
          functions.logger.error("Notification retry failed.", {
            notificationId: ref.id,
            errorCode: error.code || "unknown",
          });
        }
      })
    );

    return null;
  });

exports.createAndDeliverNotification = createAndDeliverNotification;
exports.deliverNotification = deliverNotification;
