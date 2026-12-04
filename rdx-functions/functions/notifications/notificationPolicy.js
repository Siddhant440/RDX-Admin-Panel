"use strict";

const crypto = require("node:crypto");

const CUSTOMER_TOPIC = "all_customers";
const ADMIN_TOPIC = "all_admins";
const ORDER_DECISION_WINDOW_MS = 5 * 60 * 1000;

function notificationDocumentId(category, eventId) {
  const hash = crypto.createHash("sha256").update(String(eventId)).digest("hex");
  return `auto_${category}_${hash}`;
}

function buildAdminOrderNotification(orderId, order = {}, createdAt = null) {
  const name = String(order.customer_name || "").trim() || "A customer";
  const amount = Number(order.total);
  const amountText = Number.isFinite(amount) && amount > 0
    ? ` Total: Rs. ${amount.toFixed(2)}.`
    : "";

  return {
    id: notificationDocumentId("order_admin", orderId),
    data: {
      title: "New app order",
      message: `${name} placed order #${orderId}.${amountText}`,
      category: "order",
      source_id: orderId,
      order_total: Number.isFinite(amount) ? amount : null,
      audience: "admin",
      created_at: createdAt,
      order_decision_expires_at: new Date(
        Date.now() + ORDER_DECISION_WINDOW_MS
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

function buildOrderStatusNotificationCopy(status, orderId, previousStatus) {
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

  return {
    customer: customerCopy,
    admin: {
      title: "Order status updated",
      message: adminMessage,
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

function isMenuItemVisible(data = {}) {
  const isAvailable = data.is_available ?? data.available;
  const showOnMobile = data.show_on_mobile_app ?? data.showOnMobileApp;
  return isAvailable !== false && showOnMobile !== false;
}

function toDate(value) {
  if (!value) return null;
  if (value instanceof Date) return value;
  if (typeof value.toDate === "function") return value.toDate();
  const parsed = new Date(value);
  return Number.isNaN(parsed.getTime()) ? null : parsed;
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
}) {
  return {
    topic,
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

module.exports = {
  CUSTOMER_TOPIC,
  ADMIN_TOPIC,
  ORDER_DECISION_WINDOW_MS,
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
};
