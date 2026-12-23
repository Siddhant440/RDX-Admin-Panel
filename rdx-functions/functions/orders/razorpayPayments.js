"use strict";

const crypto = require("node:crypto");
const admin = require("firebase-admin");
const functions = require("firebase-functions/v1");
const { defineSecret } = require("firebase-functions/params");
const { HttpsError } = functions.https;
const { requireRestaurantUser } = require("../auth/roles");
const { generateOrderId } = require("./orderId");

const razorpayKeyId = defineSecret("RAZORPAY_KEY_ID");
const razorpayKeySecret = defineSecret("RAZORPAY_KEY_SECRET");
const razorpayWebhookSecret = defineSecret("RAZORPAY_WEBHOOK_SECRET");
const db = admin.firestore();

function getCredentials() {
  const keyId = razorpayKeyId.value().trim();
  const keySecret = razorpayKeySecret.value().trim();
  if (!keyId || !keySecret) {
    throw new HttpsError(
      "failed-precondition",
      "Online payment is not configured. Please contact support."
    );
  }
  return { keyId, keySecret };
}

function onRazorpayCall(operation, handler) {
  return functions
    .region("us-central1")
    .runWith({
      timeoutSeconds: 30,
      secrets: [razorpayKeyId, razorpayKeySecret],
    })
    .https.onCall(async (data, context) => {
      const startedAt = Date.now();
      try {
        const result = await handler({ data, auth: context.auth });
        functions.logger.info("Razorpay callable timing", {
          operation,
          duration_ms: Date.now() - startedAt,
        });
        return result;
      } catch (error) {
        functions.logger.error("Razorpay callable failed", {
          operation,
          duration_ms: Date.now() - startedAt,
          code:
            error && typeof error.code === "string" ? error.code : "unknown",
        });
        throw error;
      }
    });
}

function requireUid(request) {
  const uid = request.auth && request.auth.uid;
  if (!uid) {
    throw new HttpsError("unauthenticated", "Sign in before paying.");
  }
  return uid;
}

function validateOrderId(value) {
  if (typeof value !== "string" || !value.trim() || value.trim().length > 128) {
    throw new HttpsError("invalid-argument", "A valid order_id is required.");
  }
  return value.trim();
}

function amountToPaise(total) {
  const amount = Number(total);
  if (!Number.isFinite(amount) || amount < 0) {
    throw new HttpsError(
      "failed-precondition",
      "The order total is invalid."
    );
  }
  return Math.round(amount * 100);
}

function hasValidPaymentSignature(orderId, paymentId, signature, secret) {
  if (
    typeof secret !== "string" ||
    !secret ||
    typeof orderId !== "string" ||
    typeof paymentId !== "string" ||
    typeof signature !== "string" ||
    !/^[a-f0-9]{64}$/i.test(signature)
  ) {
    return false;
  }

  const expected = crypto
    .createHmac("sha256", secret)
    .update(`${orderId}|${paymentId}`)
    .digest();
  const supplied = Buffer.from(signature, "hex");
  return supplied.length === expected.length &&
    crypto.timingSafeEqual(supplied, expected);
}

function hasValidWebhookSignature(rawBody, signature, secret) {
  if (
    typeof secret !== "string" ||
    !secret ||
    !Buffer.isBuffer(rawBody) ||
    typeof signature !== "string" ||
    !/^[a-f0-9]{64}$/i.test(signature)
  ) {
    return false;
  }
  const expected = crypto
    .createHmac("sha256", secret)
    .update(rawBody)
    .digest();
  const supplied = Buffer.from(signature, "hex");
  return supplied.length === expected.length &&
    crypto.timingSafeEqual(supplied, expected);
}

function authorizationHeader(keyId, keySecret) {
  return `Basic ${Buffer.from(`${keyId}:${keySecret}`).toString("base64")}`;
}

async function razorpayRequest(path, { keyId, keySecret, method = "GET", body }) {
  let response;
  try {
    response = await fetch(`https://api.razorpay.com/v1/${path}`, {
      method,
      headers: {
        Authorization: authorizationHeader(keyId, keySecret),
        "Content-Type": "application/json",
      },
      ...(body ? { body: JSON.stringify(body) } : {}),
    });
  } catch (_) {
    throw new HttpsError(
      "unavailable",
      "Razorpay could not be reached. Please try again."
    );
  }

  let result;
  try {
    result = await response.json();
  } catch (_) {
    result = null;
  }
  if (!response.ok || !result || typeof result !== "object") {
    const razorpayCode =
      typeof result?.error?.code === "string" ? result.error.code : null;
    console.error("Razorpay API returned an unsuccessful response.", {
      path,
      status: response.status,
      code: razorpayCode,
    });
    throw new HttpsError(
      "unavailable",
      "Razorpay could not process this payment request.",
      {
        provider: "razorpay",
        status: response.status,
        ...(razorpayCode ? { code: razorpayCode } : {}),
      }
    );
  }
  return result;
}

async function createStaffGatewayOrder({ paymentDraftId, total }) {
  const amount = amountToPaise(total);
  if (amount < 100) {
    throw new HttpsError(
      "failed-precondition",
      "The order total is below the minimum Razorpay payment amount."
    );
  }

  const { keyId, keySecret } = getCredentials();
  const receipt = crypto
    .createHash("sha256")
    .update(paymentDraftId)
    .digest("hex")
    .slice(0, 40);
  const gatewayOrder = await razorpayRequest("orders", {
    keyId,
    keySecret,
    method: "POST",
    body: {
      amount,
      currency: "INR",
      receipt,
      notes: { staff_payment_draft_id: paymentDraftId },
    },
  });
  if (
    typeof gatewayOrder.id !== "string" ||
    gatewayOrder.amount !== amount ||
    gatewayOrder.currency !== "INR"
  ) {
    throw new HttpsError(
      "unavailable",
      "Razorpay returned an invalid payment order."
    );
  }
  return {
    key_id: keyId,
    razorpay_order_id: gatewayOrder.id,
    amount,
    currency: "INR",
  };
}

async function createExistingStaffGatewayOrder({ orderId, total }) {
  const amount = amountToPaise(total);
  if (amount < 100) {
    throw new HttpsError(
      "failed-precondition",
      "The order total is below the minimum Razorpay payment amount."
    );
  }

  const { keyId, keySecret } = getCredentials();
  const receipt = crypto
    .createHash("sha256")
    .update(orderId)
    .digest("hex")
    .slice(0, 40);
  const gatewayOrder = await razorpayRequest("orders", {
    keyId,
    keySecret,
    method: "POST",
    body: {
      amount,
      currency: "INR",
      receipt,
      notes: { firebase_order_id: orderId, payment_source: "admin" },
    },
  });
  if (
    typeof gatewayOrder.id !== "string" ||
    gatewayOrder.amount !== amount ||
    gatewayOrder.currency !== "INR"
  ) {
    throw new HttpsError(
      "unavailable",
      "Razorpay returned an invalid payment order."
    );
  }
  return {
    key_id: keyId,
    razorpay_order_id: gatewayOrder.id,
    amount,
    currency: "INR",
  };
}

async function completeStaffPaymentDraft({
  draftRef,
  uid,
  razorpayOrderId,
  razorpayPaymentId,
}) {
  const initialDraft = await draftRef.get();
  if (
    !initialDraft.exists ||
    (uid && initialDraft.get("created_by") !== uid)
  ) {
    throw new HttpsError("not-found", "Payment draft not found.");
  }
  const promotionRefs = (initialDraft.get("promotion_refs") || [])
    .filter(
      ({ collection, id }) =>
        ["coupons", "offers"].includes(collection) &&
        typeof id === "string" &&
        id.length > 0 &&
        !id.includes("/")
    )
    .map(({ collection, id }) => db.collection(collection).doc(id));
  const orderId = generateOrderId();
  const orderRef = db.collection("orders").doc(orderId);

  const completedOrderId = await db.runTransaction(async (transaction) => {
    const latest = await transaction.get(draftRef);
    if (
      !latest.exists ||
      (uid && latest.get("created_by") !== uid)
    ) {
      throw new HttpsError("not-found", "Payment draft not found.");
    }
    if (latest.get("status") === "paid") {
      if (latest.get("razorpay_payment_id") !== razorpayPaymentId) {
        throw new HttpsError(
          "failed-precondition",
          "A different payment has already been applied to this draft."
        );
      }
      return latest.get("order_id");
    }
    if (
      latest.get("status") !== "pending" ||
      latest.get("razorpay_order_id") !== razorpayOrderId ||
      !latest.get("order_data")
    ) {
      throw new HttpsError(
        "failed-precondition",
        "This payment draft is no longer payable."
      );
    }

    const promotions = await Promise.all(
      promotionRefs.map((ref) => transaction.get(ref))
    );
    const now = admin.firestore.FieldValue.serverTimestamp();
    const orderData = {
      ...latest.get("order_data"),
      payment_method: "online",
      payment_status: "paid",
      payment_provider: "razorpay",
      razorpay_order_id: razorpayOrderId,
      razorpay_payment_id: razorpayPaymentId,
      paid_at: now,
      created_at: now,
      updated_at: now,
    };
    transaction.create(orderRef, orderData);
    promotions.forEach((snapshot, index) => {
      if (!snapshot.exists) return;
      const usageCount =
        Number(snapshot.get("usage_count") ?? snapshot.get("usageCount") ?? 0) ||
        0;
      transaction.update(promotionRefs[index], {
        usage_count: usageCount + 1,
        updated_at: now,
      });
    });
    transaction.update(draftRef, {
      status: "paid",
      order_id: orderId,
      razorpay_payment_id: razorpayPaymentId,
      paid_at: now,
      updated_at: now,
    });
    return orderId;
  });

  return completedOrderId;
}

function toOrderResponse(orderId, order) {
  const response = {
    ...order,
    id: orderId,
  };
  for (const [key, value] of Object.entries(response)) {
    if (value && typeof value.toDate === "function") {
      response[key] = value.toDate().toISOString();
    }
  }
  return response;
}

async function getPayableOrder(orderId, uid, { allowPaid = false } = {}) {
  const orderRef = db.collection("orders").doc(orderId);
  const snapshot = await orderRef.get();
  if (!snapshot.exists) {
    throw new HttpsError("not-found", "Order not found.");
  }

  const order = snapshot.data() || {};
  if (order.customer_id !== uid) {
    throw new HttpsError(
      "permission-denied",
      "You can only pay for your own orders."
    );
  }
  if (String(order.status || "").toLowerCase() === "cancelled") {
    throw new HttpsError("failed-precondition", "This order was cancelled.");
  }
  if (String(order.payment_method || "").toLowerCase() !== "online") {
    throw new HttpsError(
      "failed-precondition",
      "This order is not configured for online payment."
    );
  }
  if (!allowPaid && String(order.payment_status || "").toLowerCase() === "paid") {
    throw new HttpsError("failed-precondition", "This order is already paid.");
  }
  return { orderRef, order };
}

async function markOrderPaid({
  orderRef,
  orderId,
  uid,
  razorpayOrderId,
  razorpayPaymentId,
  expectedAmount,
}) {
  await db.runTransaction(async (transaction) => {
    const latest = await transaction.get(orderRef);
    if (
      !latest.exists ||
      (uid && latest.get("customer_id") !== uid) ||
      latest.get("razorpay_order_id") !== razorpayOrderId ||
      latest.get("status") === "cancelled" ||
      amountToPaise(latest.get("total")) !== expectedAmount ||
      String(latest.get("payment_method") || "").toLowerCase() !== "online"
    ) {
      throw new HttpsError(
        "failed-precondition",
        "This order can no longer be marked paid."
      );
    }

    if (latest.get("payment_status") === "paid") {
      if (latest.get("razorpay_payment_id") !== razorpayPaymentId) {
        throw new HttpsError(
          "failed-precondition",
          "A different payment has already been applied to this order."
        );
      }
      return;
    }

    transaction.update(orderRef, {
      payment_status: "paid",
      payment_method: "online",
      payment_provider: "razorpay",
      razorpay_payment_id: razorpayPaymentId,
      ...(latest.get("status") === "payment_pending"
        ? { status: "pending" }
        : {}),
      paid_at: admin.firestore.FieldValue.serverTimestamp(),
      updated_at: admin.firestore.FieldValue.serverTimestamp(),
    });
  });
  const paidOrder = await orderRef.get();
  return toOrderResponse(orderId, paidOrder.data() || {});
}

exports.createRazorpayOrder = onRazorpayCall(
  "createRazorpayOrder",
  async (request) => {
    const uid = requireUid(request);
    const orderId = validateOrderId(request.data && request.data.order_id);
    const { orderRef, order } = await getPayableOrder(orderId, uid, {
      allowPaid: true,
    });
    if (String(order.payment_status || "").toLowerCase() === "paid") {
      return {
        is_paid: true,
        order: toOrderResponse(orderId, order),
      };
    }

    const amount = amountToPaise(order.total);
    const { keyId, keySecret } = getCredentials();

    if (amount === 0) {
      await db.runTransaction(async (transaction) => {
        const latest = await transaction.get(orderRef);
        if (
          !latest.exists ||
          latest.get("customer_id") !== uid ||
          latest.get("payment_status") === "paid" ||
          latest.get("status") === "cancelled" ||
          amountToPaise(latest.get("total")) !== 0
        ) {
          throw new HttpsError(
            "failed-precondition",
            "This order can no longer be paid."
          );
        }
        transaction.update(orderRef, {
          payment_status: "paid",
          payment_method: "online",
          payment_provider: "zero_total",
          ...(latest.get("status") === "payment_pending"
            ? { status: "pending" }
            : {}),
          paid_at: admin.firestore.FieldValue.serverTimestamp(),
          updated_at: admin.firestore.FieldValue.serverTimestamp(),
        });
      });
      const paidOrder = await orderRef.get();
      return {
        is_paid: true,
        order: toOrderResponse(orderId, paidOrder.data() || {}),
      };
    }

    if (amount < 100) {
      throw new HttpsError(
        "failed-precondition",
        "The order total is below the minimum Razorpay payment amount."
      );
    }

    if (order.razorpay_order_id) {
      return {
        is_paid: false,
        key_id: keyId,
        razorpay_order_id: order.razorpay_order_id,
        amount,
        currency: "INR",
      };
    }

    const receipt = crypto
      .createHash("sha256")
      .update(orderId)
      .digest("hex")
      .slice(0, 40);
    const gatewayOrder = await razorpayRequest("orders", {
      keyId,
      keySecret,
      method: "POST",
      body: {
        amount,
        currency: "INR",
        receipt,
        notes: { firebase_order_id: orderId },
      },
    });

    if (
      typeof gatewayOrder.id !== "string" ||
      gatewayOrder.amount !== amount ||
      gatewayOrder.currency !== "INR"
    ) {
      throw new HttpsError(
        "unavailable",
        "Razorpay returned an invalid payment order."
      );
    }

    const savedGatewayOrderId = await db.runTransaction(async (transaction) => {
      const latest = await transaction.get(orderRef);
      if (
        !latest.exists ||
        latest.get("customer_id") !== uid ||
        latest.get("payment_status") === "paid" ||
        latest.get("status") === "cancelled" ||
        amountToPaise(latest.get("total")) !== amount
      ) {
        throw new HttpsError(
          "failed-precondition",
          "This order can no longer be paid."
        );
      }

      const existingGatewayOrderId = latest.get("razorpay_order_id");
      if (existingGatewayOrderId) return existingGatewayOrderId;

      transaction.update(orderRef, {
        razorpay_order_id: gatewayOrder.id,
        payment_provider: "razorpay",
        updated_at: admin.firestore.FieldValue.serverTimestamp(),
      });
      return gatewayOrder.id;
    });

    return {
      is_paid: false,
      key_id: keyId,
      razorpay_order_id: savedGatewayOrderId,
      amount,
      currency: "INR",
    };
  }
);

exports.verifyRazorpayPayment = onRazorpayCall(
  "verifyRazorpayPayment",
  async (request) => {
    const uid = requireUid(request);
    const data = request.data || {};
    const orderId = validateOrderId(data.order_id);
    const razorpayOrderId =
      typeof data.razorpay_order_id === "string"
        ? data.razorpay_order_id.trim()
        : "";
    const razorpayPaymentId =
      typeof data.razorpay_payment_id === "string"
        ? data.razorpay_payment_id.trim()
        : "";
    const signature =
      typeof data.razorpay_signature === "string"
        ? data.razorpay_signature.trim()
        : "";

    if (
      !/^order_[A-Za-z0-9]+$/.test(razorpayOrderId) ||
      !/^pay_[A-Za-z0-9]+$/.test(razorpayPaymentId)
    ) {
      throw new HttpsError("invalid-argument", "Invalid Razorpay payment data.");
    }

    const { orderRef, order } = await getPayableOrder(orderId, uid, {
      allowPaid: true,
    });
    if (order.razorpay_order_id !== razorpayOrderId) {
      throw new HttpsError(
        "permission-denied",
        "The payment does not belong to this order."
      );
    }

    const { keyId, keySecret } = getCredentials();
    if (
      !hasValidPaymentSignature(
        razorpayOrderId,
        razorpayPaymentId,
        signature,
        keySecret
      )
    ) {
      throw new HttpsError(
        "permission-denied",
        "Razorpay could not verify this payment."
      );
    }

    const expectedAmount = amountToPaise(order.total);
    let payment = await razorpayRequest(
      `payments/${encodeURIComponent(razorpayPaymentId)}`,
      { keyId, keySecret }
    );
    if (
      payment.order_id !== razorpayOrderId ||
      payment.amount !== expectedAmount ||
      payment.currency !== "INR"
    ) {
      throw new HttpsError(
        "failed-precondition",
        "The Razorpay payment does not match this order."
      );
    }

    if (payment.status === "authorized") {
      payment = await razorpayRequest(
        `payments/${encodeURIComponent(razorpayPaymentId)}/capture`,
        {
          keyId,
          keySecret,
          method: "POST",
          body: { amount: expectedAmount, currency: "INR" },
        }
      );
    }
    if (
      payment.status !== "captured" ||
      payment.order_id !== razorpayOrderId ||
      payment.amount !== expectedAmount ||
      payment.currency !== "INR"
    ) {
      throw new HttpsError(
        "failed-precondition",
        "Razorpay has not captured the full payment for this order."
      );
    }

    return markOrderPaid({
      orderRef,
      orderId,
      uid,
      razorpayOrderId,
      razorpayPaymentId,
      expectedAmount,
    });
  }
);

exports.createStaffRazorpayOrderForExisting = functions
  .region("us-central1")
  .runWith({
    timeoutSeconds: 30,
    secrets: [razorpayKeyId, razorpayKeySecret],
  })
  .https.onCall(async (data, context) => {
    requireRestaurantUser(context);
    const orderId = validateOrderId(data && data.order_id);
    const orderRef = db.collection("orders").doc(orderId);
    const snapshot = await orderRef.get();
    if (!snapshot.exists) {
      throw new HttpsError("not-found", "Order not found.");
    }

    const order = snapshot.data() || {};
    if (String(order.status || "").toLowerCase() === "cancelled") {
      throw new HttpsError("failed-precondition", "This order was cancelled.");
    }
    if (String(order.payment_status || "").toLowerCase() === "paid") {
      return {
        is_paid: true,
        order: toOrderResponse(orderId, order),
      };
    }

    const amount = amountToPaise(order.total);
    if (amount === 0) {
      await db.runTransaction(async (transaction) => {
        const latest = await transaction.get(orderRef);
        if (
          !latest.exists ||
          latest.get("payment_status") === "paid" ||
          String(latest.get("status") || "").toLowerCase() === "cancelled" ||
          amountToPaise(latest.get("total")) !== 0
        ) {
          throw new HttpsError(
            "failed-precondition",
            "This order can no longer be paid."
          );
        }
        transaction.update(orderRef, {
          payment_status: "paid",
          payment_method: "online",
          payment_provider: "zero_total",
          paid_at: admin.firestore.FieldValue.serverTimestamp(),
          updated_at: admin.firestore.FieldValue.serverTimestamp(),
        });
      });
      const paidOrder = await orderRef.get();
      return {
        is_paid: true,
        order: toOrderResponse(orderId, paidOrder.data() || {}),
      };
    }
    if (amount < 100) {
      throw new HttpsError(
        "failed-precondition",
        "The order total is below the minimum Razorpay payment amount."
      );
    }

    const hasCurrentGatewayOrder =
      typeof order.razorpay_order_id === "string" &&
      order.razorpay_order_id.length > 0 &&
      order.razorpay_order_amount === amount;
    const gatewayOrder = hasCurrentGatewayOrder
      ? {
          key_id: getCredentials().keyId,
          razorpay_order_id: order.razorpay_order_id,
          amount,
          currency: "INR",
        }
      : await createExistingStaffGatewayOrder({ orderId, total: order.total });

    const savedOrderId = await db.runTransaction(async (transaction) => {
      const latest = await transaction.get(orderRef);
      if (
        !latest.exists ||
        latest.get("payment_status") === "paid" ||
        String(latest.get("status") || "").toLowerCase() === "cancelled" ||
        amountToPaise(latest.get("total")) !== amount
      ) {
        throw new HttpsError(
          "failed-precondition",
          "This order can no longer be paid."
        );
      }

      if (
        latest.get("razorpay_order_id") &&
        latest.get("razorpay_order_amount") === amount
      ) {
        return latest.get("razorpay_order_id");
      }
      transaction.update(orderRef, {
        payment_method: "online",
        payment_provider: "razorpay",
        razorpay_order_id: gatewayOrder.razorpay_order_id,
        razorpay_order_amount: amount,
        updated_at: admin.firestore.FieldValue.serverTimestamp(),
      });
      return gatewayOrder.razorpay_order_id;
    });

    return {
      is_paid: false,
      key_id: gatewayOrder.key_id,
      razorpay_order_id: savedOrderId,
      amount,
      currency: "INR",
    };
  });

exports.verifyStaffRazorpayPaymentForExisting = functions
  .region("us-central1")
  .runWith({
    timeoutSeconds: 30,
    secrets: [razorpayKeyId, razorpayKeySecret],
  })
  .https.onCall(async (data, context) => {
    requireRestaurantUser(context);
    const orderId = validateOrderId(data && data.order_id);
    const razorpayOrderId =
      typeof data?.razorpay_order_id === "string"
        ? data.razorpay_order_id.trim()
        : "";
    const razorpayPaymentId =
      typeof data?.razorpay_payment_id === "string"
        ? data.razorpay_payment_id.trim()
        : "";
    const signature =
      typeof data?.razorpay_signature === "string"
        ? data.razorpay_signature.trim()
        : "";
    if (
      !/^order_[A-Za-z0-9]+$/.test(razorpayOrderId) ||
      !/^pay_[A-Za-z0-9]+$/.test(razorpayPaymentId)
    ) {
      throw new HttpsError("invalid-argument", "Invalid Razorpay payment data.");
    }

    const orderRef = db.collection("orders").doc(orderId);
    const orderSnapshot = await orderRef.get();
    if (!orderSnapshot.exists) {
      throw new HttpsError("not-found", "Order not found.");
    }
    const order = orderSnapshot.data() || {};
    if (String(order.status || "").toLowerCase() === "cancelled") {
      throw new HttpsError("failed-precondition", "This order was cancelled.");
    }
    if (
      String(order.payment_method || "").toLowerCase() !== "online" ||
      order.razorpay_order_id !== razorpayOrderId
    ) {
      throw new HttpsError(
        "permission-denied",
        "The payment does not belong to this order."
      );
    }
    const { keyId, keySecret } = getCredentials();
    if (
      !hasValidPaymentSignature(
        razorpayOrderId,
        razorpayPaymentId,
        signature,
        keySecret
      )
    ) {
      throw new HttpsError(
        "permission-denied",
        "Razorpay could not verify this payment."
      );
    }

    const expectedAmount = amountToPaise(order.total);
    let payment = await razorpayRequest(
      `payments/${encodeURIComponent(razorpayPaymentId)}`,
      { keyId, keySecret }
    );
    if (
      payment.order_id !== razorpayOrderId ||
      payment.amount !== expectedAmount ||
      payment.currency !== "INR"
    ) {
      throw new HttpsError(
        "failed-precondition",
        "The Razorpay payment does not match this order."
      );
    }
    if (payment.status === "authorized") {
      payment = await razorpayRequest(
        `payments/${encodeURIComponent(razorpayPaymentId)}/capture`,
        {
          keyId,
          keySecret,
          method: "POST",
          body: { amount: expectedAmount, currency: "INR" },
        }
      );
    }
    if (
      payment.status !== "captured" ||
      payment.order_id !== razorpayOrderId ||
      payment.amount !== expectedAmount ||
      payment.currency !== "INR"
    ) {
      throw new HttpsError(
        "failed-precondition",
        "Razorpay has not captured the full payment for this order."
      );
    }

    return markOrderPaid({
      orderRef,
      orderId,
      razorpayOrderId,
      razorpayPaymentId,
      expectedAmount,
    });
  });

exports.verifyStaffRazorpayPayment = functions
  .region("us-central1")
  .runWith({
    timeoutSeconds: 30,
    secrets: [razorpayKeyId, razorpayKeySecret],
  })
  .https.onCall(async (data, context) => {
    const { uid } = requireRestaurantUser(context);
    const paymentDraftId = validateOrderId(
      data && data.payment_draft_id
    );
    const razorpayOrderId =
      typeof data?.razorpay_order_id === "string"
        ? data.razorpay_order_id.trim()
        : "";
    const razorpayPaymentId =
      typeof data?.razorpay_payment_id === "string"
        ? data.razorpay_payment_id.trim()
        : "";
    const signature =
      typeof data?.razorpay_signature === "string"
        ? data.razorpay_signature.trim()
        : "";

    if (
      !/^order_[A-Za-z0-9]+$/.test(razorpayOrderId) ||
      !/^pay_[A-Za-z0-9]+$/.test(razorpayPaymentId)
    ) {
      throw new HttpsError("invalid-argument", "Invalid Razorpay payment data.");
    }

    const draftRef = db.collection("staff_payment_drafts").doc(paymentDraftId);
    const draftSnapshot = await draftRef.get();
    if (!draftSnapshot.exists || draftSnapshot.get("created_by") !== uid) {
      throw new HttpsError("not-found", "Payment draft not found.");
    }
    const draft = draftSnapshot.data() || {};
    if (
      draft.razorpay_order_id !== razorpayOrderId ||
      !draft.order_data
    ) {
      throw new HttpsError(
        "failed-precondition",
        "This payment draft is no longer payable."
      );
    }

    const expectedAmount = amountToPaise(draft.order_data.total);
    const { keyId, keySecret } = getCredentials();
    if (
      !hasValidPaymentSignature(
        razorpayOrderId,
        razorpayPaymentId,
        signature,
        keySecret
      )
    ) {
      throw new HttpsError(
        "permission-denied",
        "Razorpay could not verify this payment."
      );
    }

    if (draft.status === "paid") {
      if (
        draft.razorpay_payment_id !== razorpayPaymentId ||
        typeof draft.order_id !== "string"
      ) {
        throw new HttpsError(
          "failed-precondition",
          "A different payment has already been applied to this draft."
        );
      }
      const paidOrder = await db.collection("orders").doc(draft.order_id).get();
      if (
        !paidOrder.exists ||
        paidOrder.get("payment_status") !== "paid" ||
        paidOrder.get("razorpay_payment_id") !== razorpayPaymentId
      ) {
        throw new HttpsError(
          "failed-precondition",
          "The paid order could not be confirmed."
        );
      }
      return toOrderResponse(draft.order_id, paidOrder.data() || {});
    }
    if (draft.status !== "pending") {
      throw new HttpsError(
        "failed-precondition",
        "This payment draft is no longer payable."
      );
    }

    let payment = await razorpayRequest(
      `payments/${encodeURIComponent(razorpayPaymentId)}`,
      { keyId, keySecret }
    );
    if (
      payment.order_id !== razorpayOrderId ||
      payment.amount !== expectedAmount ||
      payment.currency !== "INR"
    ) {
      throw new HttpsError(
        "failed-precondition",
        "The Razorpay payment does not match this order."
      );
    }
    if (payment.status === "authorized") {
      payment = await razorpayRequest(
        `payments/${encodeURIComponent(razorpayPaymentId)}/capture`,
        {
          keyId,
          keySecret,
          method: "POST",
          body: { amount: expectedAmount, currency: "INR" },
        }
      );
    }
    if (
      payment.status !== "captured" ||
      payment.order_id !== razorpayOrderId ||
      payment.amount !== expectedAmount ||
      payment.currency !== "INR"
    ) {
      throw new HttpsError(
        "failed-precondition",
        "Razorpay has not captured the full payment for this order."
      );
    }

    const completedOrderId = await completeStaffPaymentDraft({
      draftRef,
      uid,
      razorpayOrderId,
      razorpayPaymentId,
    });

    const paidOrder = await db.collection("orders").doc(completedOrderId).get();
    return toOrderResponse(completedOrderId, paidOrder.data() || {});
  });

exports.razorpayWebhook = functions
  .region("us-central1")
  .runWith({
    timeoutSeconds: 30,
    secrets: [razorpayWebhookSecret],
  })
  .https.onRequest(async (request, response) => {
    if (request.method !== "POST") {
      response.status(405).send("Method not allowed.");
      return;
    }

    const signature = request.get("x-razorpay-signature") || "";
    const webhookSecret = razorpayWebhookSecret.value().trim();
    if (!webhookSecret) {
      response.status(500).send("Webhook secret is not configured.");
      return;
    }
    if (
      !hasValidWebhookSignature(
        request.rawBody,
        signature,
        webhookSecret
      )
    ) {
      response.status(400).send("Invalid webhook signature.");
      return;
    }

    const event = request.body;
    const payment = event && event.payload && event.payload.payment
      ? event.payload.payment.entity
      : null;
    if (
      event?.event !== "payment.captured" ||
      !payment ||
      !/^order_[A-Za-z0-9]+$/.test(String(payment.order_id || "")) ||
      !/^pay_[A-Za-z0-9]+$/.test(String(payment.id || "")) ||
      payment.status !== "captured"
    ) {
      response.status(200).json({ received: true });
      return;
    }

    const matches = await db
      .collection("orders")
      .where("razorpay_order_id", "==", payment.order_id)
      .limit(1)
      .get();
    if (matches.empty) {
      const drafts = await db
        .collection("staff_payment_drafts")
        .where("razorpay_order_id", "==", payment.order_id)
        .limit(1)
        .get();
      if (drafts.empty) {
        response.status(200).json({ received: true });
        return;
      }

      const draftSnapshot = drafts.docs[0];
      const draft = draftSnapshot.data() || {};
      if (
        payment.currency !== "INR" ||
        !draft.order_data ||
        payment.amount !== amountToPaise(draft.order_data.total)
      ) {
        response.status(200).json({ received: true });
        return;
      }

      try {
        await completeStaffPaymentDraft({
          draftRef: draftSnapshot.ref,
          uid: null,
          razorpayOrderId: payment.order_id,
          razorpayPaymentId: payment.id,
        });
      } catch (error) {
        if (error instanceof HttpsError) {
          response.status(200).json({ received: true });
          return;
        }
        throw error;
      }
      response.status(200).json({ received: true });
      return;
    }

    const orderSnapshot = matches.docs[0];
    const order = orderSnapshot.data() || {};
    if (
      payment.currency !== "INR" ||
      payment.amount !== amountToPaise(order.total)
    ) {
      response.status(200).json({ received: true });
      return;
    }

    try {
      await markOrderPaid({
        orderRef: orderSnapshot.ref,
        orderId: orderSnapshot.id,
        razorpayOrderId: payment.order_id,
        razorpayPaymentId: payment.id,
        expectedAmount: payment.amount,
      });
    } catch (error) {
      if (error instanceof HttpsError) {
        response.status(200).json({ received: true });
        return;
      }
      throw error;
    }
    response.status(200).json({ received: true });
});

exports._private = {
  amountToPaise,
  hasValidPaymentSignature,
  hasValidWebhookSignature,
  createStaffGatewayOrder,
};
exports.secrets = [razorpayKeyId, razorpayKeySecret];
