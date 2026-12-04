"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const {
  CUSTOMER_TOPIC,
  ADMIN_TOPIC,
  notificationDocumentId,
  buildAdminOrderNotification,
  buildPaymentNotificationCopy,
  buildOrderStatusNotificationCopy,
  isAdminInitiatedOrderStatusChange,
  isAdminInitiatedPaymentChange,
  createFcmMessage,
  isMenuItemVisible,
  isPromotionActive,
  isLivePosPromotion,
} = require("./notificationPolicy");

test("FCM message targets the customer topic with string data values", () => {
  const message = createFcmMessage({
    notificationId: "notification-1",
    title: "New offer",
    message: "An offer is available.",
    category: "offer",
  });

  test("FCM message can target the admin topic", () => {
    const message = createFcmMessage({
      notificationId: "admin-1",
      title: "New support request",
      message: "Customer support: Order issue",
      category: "support",
      topic: ADMIN_TOPIC,
    });

    assert.equal(message.topic, ADMIN_TOPIC);
    assert.equal(message.data.category, "support");
  });

  assert.equal(message.topic, CUSTOMER_TOPIC);
  assert.deepEqual(message.notification, {
    title: "New offer",
    body: "An offer is available.",
  });
  assert.deepEqual(message.data, {
    notification_id: "notification-1",
    category: "offer",
  });
});

test("admin FCM messages enable the Android default notification sound", () => {
  const adminMessage = createFcmMessage({
    notificationId: "admin-1",
    title: "New app order",
    message: "A customer placed a new order.",
    category: "order",
    topic: ADMIN_TOPIC,
  });
  const customerMessage = createFcmMessage({
    notificationId: "customer-1",
    title: "Order received",
    message: "We have received your order.",
    category: "order",
  });

  assert.deepEqual(adminMessage.android, {
    notification: { sound: "default" },
  });
  assert.equal(customerMessage.android, undefined);
});

test("menu notifications require the item to be visible and available", () => {
  assert.equal(isMenuItemVisible({}), true);
  assert.equal(isMenuItemVisible({ is_available: false }), false);
  assert.equal(isMenuItemVisible({ show_on_mobile_app: false }), false);
});

test("promotions are sent only while their effective dates are active", () => {
  const now = new Date("2026-11-15T00:00:00Z");
  assert.equal(
    isPromotionActive({
      status: "active",
      start_date: new Date("2026-11-14T00:00:00Z"),
      end_date: new Date("2026-11-16T00:00:00Z"),
    }, now),
    true
  );
  assert.equal(
    isPromotionActive({
      status: "scheduled",
      start_date: new Date("2026-11-16T00:00:00Z"),
    }, now),
    false
  );
});

test("Live POS promotions are not customer-app promotions", () => {
  for (const audience of ["pos", "Live POS", "live_pos", "walk-in", "staff"]) {
    assert.equal(isLivePosPromotion({ audience }), true);
  }
  assert.equal(isLivePosPromotion({ channel: "Live POS" }), true);
  assert.equal(isLivePosPromotion({ promotion_channel: "live_pos" }), true);
  assert.equal(isLivePosPromotion({ audience: "app" }), false);
  assert.equal(isLivePosPromotion({}), false);
});

test("admin order notification has a stable ID and correct order details", () => {
  const start = Date.now();
  const notification = buildAdminOrderNotification("ORD-123", {
    customer_name: "Customer One",
    total: 250,
  });

  assert.equal(notification.id, notificationDocumentId("order_admin", "ORD-123"));
  assert.equal(notification.data.title, "New app order");
  assert.equal(
    notification.data.message,
    "Customer One placed order #ORD-123. Total: Rs. 250.00."
  );
  assert.equal(notification.data.category, "order");
  assert.equal(notification.data.source_id, "ORD-123");
  assert.equal(notification.data.order_total, 250);
  assert.equal(notification.data.audience, "admin");
  assert.equal(notification.data.delivery_status, "pending");
  assert.ok(notification.data.order_decision_expires_at instanceof Date);
  assert.ok(
    notification.data.order_decision_expires_at.getTime() >=
      start + 5 * 60 * 1000 - 100
  );
  assert.ok(
    notification.data.order_decision_expires_at.getTime() <=
      start + 5 * 60 * 1000 + 100
  );
});

test("payment notification copy includes the order, method, and amount", () => {
  assert.deepEqual(
    buildPaymentNotificationCopy("ORD-123", {
      payment_method: "online",
      total: 250,
    }),
    {
      title: "Payment received",
      message: "Payment received for order #ORD-123 via online. Total: Rs. 250.00.",
    }
  );
  assert.deepEqual(
    buildPaymentNotificationCopy("ORD-124", {}),
    {
      title: "Payment received",
      message:
        "Payment received for order #ORD-124 via the selected payment method.",
    }
  );
});

test("order status notification copy is audience-specific", () => {
  const copy = buildOrderStatusNotificationCopy("ready", "ORD-123", "preparing");

  assert.deepEqual(copy.customer, {
    title: "Your order is ready",
    message: "Your order is ready. Check the app for pickup or delivery details.",
  });
  assert.deepEqual(copy.admin, {
    title: "Order status updated",
    message: "Order #ORD-123 moved from Preparing to Ready.",
  });
  assert.equal(
    buildOrderStatusNotificationCopy("delivered", "ORD-123").customer.message,
    "Your order has been delivered. Enjoy your meal!"
  );
  assert.equal(
    buildOrderStatusNotificationCopy("cancelled", "ORD-123").customer.message
      .includes("ORD-123"),
    false
  );
});

test("admin order status changes do not route notifications back to admin", () => {
  assert.equal(
    isAdminInitiatedOrderStatusChange({
      customer_id: "customer-1",
      status: "ready",
      status_updated_by: "admin-1",
    }),
    true
  );
  assert.equal(
    isAdminInitiatedOrderStatusChange({
      customer_id: "customer-1",
      status: "cancelled",
      cancelled_by: "customer-1",
    }),
    false
  );
  assert.equal(
    isAdminInitiatedOrderStatusChange({
      customer_id: "customer-1",
      status: "cancelled",
      cancelled_by: "admin-1",
    }),
    true
  );
});

test("admin payment settlement does not notify the settling admin", () => {
  assert.equal(
    isAdminInitiatedPaymentChange({ settled_by: "admin-1" }),
    true
  );
  assert.equal(isAdminInitiatedPaymentChange({}), false);
});
