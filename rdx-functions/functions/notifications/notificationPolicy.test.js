"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const {
  CUSTOMER_TOPIC,
  ADMIN_TOPIC,
  CUSTOMER_NOTIFICATION_TARGET_SECTIONS,
  isValidCustomerNotificationTargetSection,
  notificationDocumentId,
  orderStatusNotificationEventId,
  buildAdminOrderNotification,
  buildPaymentNotificationCopy,
  buildOrderStatusNotificationCopy,
  isAdminInitiatedOrderStatusChange,
  isAdminInitiatedPaymentChange,
  orderStatusNotificationUserId,
  createFcmMessage,
  customerNotificationTarget,
  isMenuItemVisible,
  shouldNotifyMenuItemCreated,
  isNotificationDue,
  isPromotionActive,
  isLivePosPromotion,
} = require("./notificationPolicy");

test("customer notification target sections use the supported values", () => {
  for (const section of CUSTOMER_NOTIFICATION_TARGET_SECTIONS) {
    assert.equal(isValidCustomerNotificationTargetSection(section), true);
  }
  assert.equal(isValidCustomerNotificationTargetSection("unknown"), false);
  assert.equal(isValidCustomerNotificationTargetSection(null), false);
});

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

test("private FCM messages target device tokens instead of a topic", () => {
  const message = createFcmMessage({
    notificationId: "private-1",
    title: "Order update",
    message: "Your order is ready.",
    category: "order",
    tokens: ["token-user-1", "token-user-2"],
  });

  assert.deepEqual(message.tokens, ["token-user-1", "token-user-2"]);
  assert.equal("topic" in message, false);
});

test("customer notification targets use the owner UID when available", () => {
  assert.deepEqual(customerNotificationTarget(" user-1 "), {
    audience: "user",
    userId: "user-1",
  });
  assert.deepEqual(customerNotificationTarget(""), {
    audience: "allApp",
  });
});

test("order status notification IDs are stable for the same transition", () => {
  assert.equal(
    orderStatusNotificationEventId("ORD-123", " Preparing ", "READY"),
    orderStatusNotificationEventId("ORD-123", "preparing", "ready")
  );
  assert.notEqual(
    orderStatusNotificationEventId("ORD-123", "preparing", "ready"),
    orderStatusNotificationEventId("ORD-123", "ready", "delivered")
  );
});

test("order status notifications only use the order customer UID", () => {
  assert.equal(orderStatusNotificationUserId({
    customer_id: " customer-1 ",
    user_id: "admin-1",
  }), "customer-1");
  assert.equal(orderStatusNotificationUserId({
    customer_id: null,
    user_id: "admin-1",
  }), "");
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

test("menu item notifications require the New tag and a visible item", () => {
  assert.equal(shouldNotifyMenuItemCreated({}), false);
  assert.equal(shouldNotifyMenuItemCreated({ tags: ["Featured"] }), false);
  assert.equal(shouldNotifyMenuItemCreated({ tags: [" New "] }), true);
  assert.equal(shouldNotifyMenuItemCreated({ tags: ["NEW"] }), true);
  assert.equal(
    shouldNotifyMenuItemCreated({
      tags: ["new"],
      show_on_mobile_app: false,
    }),
    false
  );
  assert.equal(shouldNotifyMenuItemCreated({ tags: "new" }), false);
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

test("future scheduled notifications are not eligible for delivery", () => {
  const now = new Date("2026-12-06T12:00:00Z");
  assert.equal(
    isNotificationDue({
      scheduled: true,
      scheduled_at: new Date("2026-12-06T13:00:00Z"),
    }, now),
    false
  );
  assert.equal(
    isNotificationDue({
      scheduled: false,
      scheduled_at: new Date("2026-12-06T13:00:00Z"),
    }, now),
    false
  );
  assert.equal(
    isNotificationDue({
      scheduled: true,
      scheduled_at: new Date("2026-12-06T11:59:00Z"),
    }, now),
    true
  );
  assert.equal(isNotificationDue({ scheduled: true }, now), false);
  assert.equal(isNotificationDue({ scheduled: false }, now), true);
});

test("admin order notification has a stable ID and correct order details", () => {
  const start = Date.now();
  const notification = buildAdminOrderNotification("ORD-123", {
    customer_name: "Customer One",
    total: 250,
    payment_method: "online",
    payment_status: "paid",
  });

  assert.equal(notification.id, notificationDocumentId("order_admin", "ORD-123"));
  assert.equal(notification.data.title, "New app order");
  assert.equal(
    notification.data.message,
    "Customer One placed order #ORD-123. Total: Rs. 250.00. Payment received via Online (UPI/Card)."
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

test("admin order notification includes pending payment method and amount", () => {
  const notification = buildAdminOrderNotification("ORD-124", {
    customer_name: "Customer Two",
    total: 90,
    payment_method: "cash",
    payment_status: "unpaid",
  });

  assert.equal(
    notification.data.message,
    "Customer Two placed order #ORD-124. Total: Rs. 90.00. Payment pending via Cash."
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

test("cancelled prepaid orders include refund details in the cancellation copy", () => {
  const copy = buildOrderStatusNotificationCopy(
    "cancelled",
    "ORD-123",
    "pending",
    {
      payment_method: "upi",
      payment_status: "paid",
      total: 250,
      reward_points_refunded: 5,
    }
  );

  assert.equal(copy.customer.title, "Order cancelled");
  assert.match(copy.customer.message, /online payment of Rs\. 250\.00/);
  assert.match(copy.customer.message, /eligible for a refund/);
  assert.match(copy.customer.message, /5 reward points/);
  assert.match(copy.admin.message, /eligible for refund processing/);
  assert.match(copy.admin.message, /5 reward points were returned/);

  const unpaid = buildOrderStatusNotificationCopy(
    "cancelled",
    "ORD-124",
    "pending",
    { payment_method: "online", payment_status: "unpaid", total: 90 }
  );
  assert.doesNotMatch(unpaid.customer.message, /refund/);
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
