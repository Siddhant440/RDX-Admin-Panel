"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const crypto = require("node:crypto");
const admin = require("firebase-admin");

if (!admin.apps.length) {
  admin.initializeApp({ projectId: "rdx-razorpay-payment-test" });
}

const {
  amountToPaise,
  hasValidPaymentSignature,
  hasValidWebhookSignature,
  createStaffGatewayOrder,
} = require("./razorpayPayments")._private;

test("Razorpay amounts are converted from INR to paise", () => {
  assert.equal(amountToPaise(125.5), 12550);
  assert.equal(amountToPaise(0), 0);
});

test("Razorpay amount conversion rejects invalid order totals", () => {
  assert.throws(() => amountToPaise(-1), { code: "failed-precondition" });
  assert.throws(() => amountToPaise(Number.NaN), {
    code: "failed-precondition",
  });
});

test("staff Razorpay checkout rejects totals below the gateway minimum", async () => {
  await assert.rejects(
    createStaffGatewayOrder({
      paymentDraftId: "draft123",
      total: 0.99,
    }),
    (error) => error.code === "failed-precondition"
  );
});

test("Razorpay callback signatures are checked with the order and payment IDs", () => {
  const orderId = "order_test123";
  const paymentId = "pay_test456";
  const secret = "test-secret";
  const signature = crypto
    .createHmac("sha256", secret)
    .update(`${orderId}|${paymentId}`)
    .digest("hex");

  assert.equal(
    hasValidPaymentSignature(orderId, paymentId, signature, secret),
    true
  );
  assert.equal(
    hasValidPaymentSignature(orderId, "pay_other", signature, secret),
    false
  );
  assert.equal(
    hasValidPaymentSignature(orderId, paymentId, "not-a-signature", secret),
    false
  );
});

test("Razorpay webhook signatures are verified against the raw request body", () => {
  const secret = "webhook-secret";
  const body = Buffer.from('{"event":"payment.captured"}');
  const signature = crypto
    .createHmac("sha256", secret)
    .update(body)
    .digest("hex");

  assert.equal(hasValidWebhookSignature(body, signature, secret), true);
  assert.equal(
    hasValidWebhookSignature(Buffer.from('{"event":"payment.failed"}'), signature, secret),
    false
  );
  assert.equal(hasValidWebhookSignature(body, "invalid", secret), false);
});
