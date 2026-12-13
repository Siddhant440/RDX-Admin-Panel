"use strict";

const crypto = require("node:crypto");

const CUSTOMER_TOPIC = "all_customers";
const ADMIN_TOPIC = "all_admins";
const ORDER_DECISION_WINDOW_MS = 5 * 60 * 1000;
const CUSTOMER_NOTIFICATION_TARGET_SECTIONS = Object.freeze([
  "order",
  "coupons_offers",
  "menu_items",
  "others",
]);

function isValidCustomerNotificationTargetSection(value) {
  return CUSTOMER_NOTIFICATION_TARGET_SECTIONS.includes(value);
}

function notificationDocumentId(category, eventId) {
  const hash = crypto.createHash("sha256").update(String(eventId)).digest("hex");
  return `auto_${category}_${hash}`;
}

function orderStatusNotificationEventId(orderId, previousStatus, status) {
  const normalizeStatus = (value) => String(value || "").trim().toLowerCase();
  return JSON.stringify([
    String(orderId),
    normalizeStatus(previousStatus),
    normalizeStatus(status),
  ]);
}

function formatOrderAmount(order = {}) {
  const amount = Number(order.total);
  return Number.isFinite(amount) && amount > 0
    ? `Rs. ${amount.toFixed(2)}`
    : "";
}

function paymentMethodLabel(value) {
  switch (String(value || "").trim().toLowerCase()) {
    case "cash":
      return "Cash";
    case "card":
      return "Card";
    case "upi":
      return "UPI";
    case "online":
      return "Online (UPI/Card)";
    case "split":
      return "Split";
    default:
      return "";
  }
}

function buildAdminOrderNotification(orderId, order = {}, createdAt = null) {
  const name = String(order.customer_name || "").trim() || "A customer";
  const amount = Number(order.total);
  const formattedAmount = formatOrderAmount(order);
  const orderCreatedAt = toDate(createdAt || order.created_at) || new Date();
  const amountText = formattedAmount
    ? ` Total: ${formattedAmount}.`
    : "";
  const paid = String(order.payment_status || "").trim().toLowerCase() === "paid";
  const paymentMethod = paymentMethodLabel(order.payment_method);
  const paymentText = paymentMethod
    ? ` ${paid ? "Payment received" : "Payment pending"} via ${paymentMethod}.`
    : paid
      ? " Payment received."
      : "";

  return {
    id: notificationDocumentId("order_admin", orderId),
    data: {
      title: "New app order",
      message: `${name} placed order #${orderId}.${amountText}${paymentText}`,
      category: "order",
      source_id: orderId,
      order_total: Number.isFinite(amount) ? amount : null,
      audience: "admin",
      created_at: createdAt || order.created_at || null,
      order_decision_expires_at: new Date(
        orderCreatedAt.getTime() + ORDER_DECISION_WINDOW_MS
      ),
      scheduled_at: null,
      sent_at: null,
      recipient_count: 0,
      scheduled: false,
      delivery_status: "pending",
      delivery_attempts: 0,
      source: "automatic",
    },
  };
}

function buildPaymentNotificationCopy(orderId, order = {}) {
  const method = String(order.payment_method || "").trim() ||
    "the selected payment method";
  const amount = Number(order.total);
  const amountText = Number.isFinite(amount) && amount > 0
    ? ` Total: Rs. ${amount.toFixed(2)}.`
    : "";

  return {
    title: "Payment received",
    message: `Payment received for order #${orderId} via ${method}.${amountText}`,
  };
}

function statusLabel(status) {
  const value = String(status || "").trim().toLowerCase();
  if (!value) return "updated";
  const label = value.replace(/[_-]+/g, " ");
  return label.charAt(0).toUpperCase() + label.slice(1);
}

function buildOrderStatusNotificationCopy(
  status,
  orderId,
  previousStatus,
  order = {}
) {
  const value = String(status || "").trim().toLowerCase();
  const label = statusLabel(value);
  const customerCopy = {
    pending: {
      title: "Order received",
      message: "We have received your order and will begin preparing it shortly.",
    },
    preparing: {
      title: "Your order is being prepared",
      message: "The kitchen is preparing your order now.",
    },
    ready: {
      title: "Your order is ready",
      message: "Your order is ready. Check the app for pickup or delivery details.",
    },
    delivered: {
      title: "Order delivered",
      message: "Your order has been delivered. Enjoy your meal!",
    },
    cancelled: {
      title: "Order cancelled",
      message: "Your order was cancelled. Contact us through the app if you need help.",
    },
  }[value] || {
    title: "Order update",
    message: `Your order status is now ${label.toLowerCase()}.`,
  };
  const previousLabel = String(previousStatus || "").trim()
    ? statusLabel(previousStatus)
    : "";
  const adminMessage = previousLabel
    ? `Order #${orderId} moved from ${previousLabel} to ${label}.`
    : `Order #${orderId} is now ${label}.`;
  const paymentMethod = String(order.payment_method || "").trim().toLowerCase();
  const isPrepaidOrder =
    value === "cancelled" &&
    String(order.payment_status || "").trim().toLowerCase() === "paid" &&
    ["online", "upi", "card"].includes(paymentMethod);
  const refundAmount = formatOrderAmount(order);
  const refundCustomerMessage = isPrepaidOrder
    ? `Your online payment${refundAmount ? ` of ${refundAmount}` : ""} is eligible for a refund. Processing time depends on your payment provider.`
    : "";
  const refundAdminMessage = isPrepaidOrder
    ? `Online payment${refundAmount ? ` of ${refundAmount}` : ""} is eligible for refund processing.`
    : "";
  const refundedPoints =
    value === "cancelled"
      ? Math.max(0, Math.floor(Number(order.reward_points_refunded) || 0))
      : 0;
  const rewardCustomerMessage = refundedPoints > 0
    ? `${refundedPoints} reward points have been returned to your account.`
    : "";
  const rewardAdminMessage = refundedPoints > 0
    ? `${refundedPoints} reward points were returned.`
    : "";

  return {
    customer: {
      ...customerCopy,
      message: [
        customerCopy.message,
        refundCustomerMessage,
        rewardCustomerMessage,
      ].filter(Boolean).join(" "),
    },
    admin: {
      title: "Order status updated",
      message: [adminMessage, refundAdminMessage, rewardAdminMessage]
        .filter(Boolean)
        .join(" "),
    },
  };
}

function isAdminInitiatedOrderStatusChange(order = {}) {
  const status = String(order.status || "").trim().toLowerCase();
  if (status !== "cancelled") return true;

  const cancelledBy = String(order.cancelled_by || "").trim();
  const customerId = String(order.customer_id || "").trim();
  return cancelledBy !== "" &&
    customerId !== "" &&
    cancelledBy !== customerId;
}

function isAdminInitiatedPaymentChange(order = {}) {
  return String(order.settled_by || "").trim() !== "";
}

function orderStatusNotificationUserId(order = {}) {
  return String(order.customer_id || "").trim();
}

function isMenuItemVisible(data = {}) {
  const isAvailable = data.is_available ?? data.available;
  const showOnMobile = data.show_on_mobile_app ?? data.showOnMobileApp;
  return isAvailable !== false && showOnMobile !== false;
}

function shouldNotifyMenuItemCreated(data = {}) {
  const tags = Array.isArray(data.tags) ? data.tags : [];
  const hasNewTag = tags.some(
    (tag) => String(tag || "").trim().toLowerCase() === "new"
  );
  return hasNewTag && isMenuItemVisible(data);
}

function toDate(value) {
  if (!value) return null;
  if (value instanceof Date) return value;
  if (typeof value.toDate === "function") return value.toDate();
  const parsed = new Date(value);
  return Number.isNaN(parsed.getTime()) ? null : parsed;
}

function isNotificationDue(notification = {}, now = new Date()) {
  if (notification.scheduled_at != null) {
    const scheduledAt = toDate(notification.scheduled_at);
    return scheduledAt !== null && scheduledAt <= now;
  }
  return notification.scheduled !== true;
}

function isPromotionActive(data = {}, now = new Date()) {
  const status = String(data.status || "").trim().toLowerCase();
  if (status === "scheduled" || status === "expired") return false;

  const startDate = toDate(data.start_date);
  const endDate = toDate(data.end_date);
  return (!startDate || startDate <= now) && (!endDate || endDate > now);
}

function isLivePosPromotion(data = {}) {
  const audience = [
    data.audience,
    data.scope,
    data.target,
    data.promotion_channel,
    data.channel,
  ]
    .map((value) =>
      String(value || "").trim().toLowerCase().replace(/[\s-]+/g, "_")
    )
    .find(Boolean);
  return ["pos", "live_pos", "staff", "admin", "walk_in"].includes(audience);
}

function createFcmMessage({
  notificationId,
  title,
  message,
  category,
  topic = CUSTOMER_TOPIC,
  tokens,
}) {
  return {
    ...(Array.isArray(tokens) ? { tokens } : { topic }),
    notification: { title, body: message },
    data: {
      notification_id: notificationId,
      category,
    },
    ...(topic === ADMIN_TOPIC
      ? { android: { notification: { sound: "default" } } }
      : {}),
    apns: {
      payload: {
        aps: { sound: "default" },
      },
    },
  };
}

function customerNotificationTarget(userId) {
  const ownerId = String(userId || "").trim();
  return ownerId
    ? { audience: "user", userId: ownerId }
    : { audience: "allApp" };
}

module.exports = {
  CUSTOMER_TOPIC,
  ADMIN_TOPIC,
  ORDER_DECISION_WINDOW_MS,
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
};
