/**
 * updateStaffOrder — edit a pending unpaid staff/POS order.
 *
 * Allowed only while status === pending and payment_status !== paid.
 * Client never sends money fields; server re-prices from menu_items + settings/fees.
 */

"use strict";

const functions = require("firebase-functions");
const admin = require("firebase-admin");
const { requireRestaurantUser } = require("../auth/roles");
const { getFreebieRewardPlan } = require("./freebieRewards");

const db = admin.firestore();

const MAX_LINES = 50;
const MAX_QTY = 99;
const MAX_ADDONS = 10;

const round2 = (n) => Math.round((n + Number.EPSILON) * 100) / 100;

function bad(message) {
  return new functions.https.HttpsError("invalid-argument", message);
}

function parseTimeToMinutes(timeStr) {
  if (!timeStr || typeof timeStr !== "string") return null;
  const [h, m] = timeStr.split(":").map(Number);
  if (Number.isNaN(h) || Number.isNaN(m)) return null;
  return h * 60 + m;
}

function istMinutes(date) {
  const ist = new Date(date.getTime() + (5 * 60 + 30) * 60 * 1000);
  return ist.getUTCHours() * 60 + ist.getUTCMinutes();
}

function isLateNight(now, startStr, endStr) {
  const start = parseTimeToMinutes(startStr);
  const end = parseTimeToMinutes(endStr);
  if (start === null || end === null) return false;
  const current = istMinutes(now);
  if (start > end) {
    return current >= start || current < end;
  }
  return current >= start && current < end;
}

function getPriceForSize(product, sizeName) {
  const hasSizes = Array.isArray(product.sizes) && product.sizes.length > 0;
  let price;
  if (!sizeName || !hasSizes) {
    if (sizeName && !hasSizes) throw bad("This item has no sizes.");
    price = Number(product.price);
  } else {
    const found = product.sizes.find(
      (s) =>
        s.name && s.name.toString().trim() === sizeName.toString().trim()
    );
    if (!found) throw bad(`Unknown size "${sizeName}".`);
    price = Number(found.price);
  }
  if (!Number.isFinite(price) || price <= 0) {
    throw new functions.https.HttpsError(
      "failed-precondition",
      `${product.name || "Item"} has no valid price.`
    );
  }
  return price;
}

function sanitizeAddOns(raw) {
  if (raw == null) return [];
  if (!Array.isArray(raw) || raw.length > MAX_ADDONS) {
    throw bad(`add_ons must be an array of at most ${MAX_ADDONS}.`);
  }
  return raw
    .map((a) => {
      const name =
        typeof a === "string"
          ? a
          : a && typeof a.name === "string"
            ? a.name
            : "";
      return { name: name.trim().slice(0, 40) };
    })
    .filter((a) => a.name);
}

// APP: ADMIN APP — edit pending unpaid staff order.
exports.updateStaffOrder = functions
  .region("us-central1")
  .https.onCall(async (data, context) => {
    const { uid } = requireRestaurantUser(context);

    const forbiddenKeys = [
      "item_total",
      "subtotal",
      "taxes",
      "tax",
      "gst",
      "gst_percent",
      "delivery_fee",
      "late_night_fee",
      "long_distance_fee",
      "total",
      "final_total",
      "price",
      "unit_price",
      "discount",
      "coupon_discount",
    ];
    for (const key of forbiddenKeys) {
      if (Object.prototype.hasOwnProperty.call(data || {}, key)) {
        throw bad(
          `Client is not allowed to send "${key}". All amounts are calculated server-side.`
        );
      }
    }

    const orderId = String((data && data.order_id) || "").trim();
    if (!orderId) throw bad("order_id is required.");

    const {
      items = null,
      order_type = null,
      table_number = null,
      customer_name = null,
      customer_phone = null,
      delivery_address = null,
      notes = null,
      apply_long_distance_fee = false,
    } = data || {};

    const orderRef = db.collection("orders").doc(orderId);

    // Pre-load fees once
    const feesSnap = await db.collection("settings").doc("fees").get();
    const fees = feesSnap.exists ? feesSnap.data() || {} : {};
    const gstPercent = Math.min(
      100,
      Math.max(0, Number(fees.gst_percent) || 0)
    );
    const lateNightFeeValue = Math.max(0, Number(fees.late_night_fee) || 0);
    const lateNightStart = (fees.late_night_start || "22:00").toString();
    const lateNightEnd = (fees.late_night_end || "06:00").toString();
    const longDistanceFeeValue = Math.max(
      0,
      Number(fees.long_distance_fee) || 0
    );
    const deliveryFeeBase = Math.max(0, Number(fees.delivery_fee) || 0);
    const freeDeliveryAbove = Math.max(
      0,
      Number(fees.free_delivery_above) || 0
    );
    const feesOn = fees.fees_enabled !== false;
    const lateNightOn = fees.late_night_delivery === true;
    const longDistanceOn = fees.long_distance_delivery === true;

    // Build order items if client sent a new item list
    let builtItems = null;
    let itemTotal = null;
    if (items != null) {
      if (!Array.isArray(items) || items.length === 0) {
        throw bad("Order must contain at least one item.");
      }
      if (items.length > MAX_LINES) {
        throw bad(`An order can have at most ${MAX_LINES} items.`);
      }
      itemTotal = 0;
      builtItems = [];
      for (const line of items) {
        if (!line || typeof line !== "object") throw bad("Invalid item.");
        const productId = (line.product_id || line.menu_item_id || "")
          .toString()
          .trim();
        const quantity = line.quantity;
        const size = line.size || line.selected_size || null;
        if (
          !productId ||
          productId.includes("/") ||
          !Number.isInteger(quantity) ||
          quantity < 1 ||
          quantity > MAX_QTY
        ) {
          throw bad(
            `Every item must have a valid product_id and an integer quantity from 1 to ${MAX_QTY}.`
          );
        }
        const productSnap = await db
          .collection("menu_items")
          .doc(productId)
          .get();
        if (!productSnap.exists) {
          throw new functions.https.HttpsError(
            "failed-precondition",
            `Product ${productId} not found.`
          );
        }
        const product = productSnap.data() || {};
        const available =
          product.is_available !== false && product.available !== false;
        if (!available) {
          throw new functions.https.HttpsError(
            "failed-precondition",
            `${product.name || "Item"} is currently unavailable.`
          );
        }
        const unitPrice = getPriceForSize(product, size);
        itemTotal += unitPrice * quantity;
        builtItems.push({
          product_id: productId,
          name: product.name || "",
          quantity,
          price: unitPrice,
          size: size || null,
          notes: (line.notes || "").toString().trim().slice(0, 200) || null,
          spice_level: line.spice_level || line.spiceLevel || null,
          add_ons: sanitizeAddOns(line.add_ons || line.addOns),
        });
      }
      itemTotal = round2(itemTotal);
    }

    const result = await db.runTransaction(async (transaction) => {
      const snap = await transaction.get(orderRef);
      if (!snap.exists) {
        throw new functions.https.HttpsError("not-found", "Order not found.");
      }
      const order = snap.data() || {};
      const status = String(order.status || "").trim().toLowerCase();
      const paymentStatus = String(order.payment_status || "unpaid")
        .trim()
        .toLowerCase();

      if (status !== "pending") {
        throw new functions.https.HttpsError(
          "failed-precondition",
          "Only pending orders can be edited. Once preparing starts, edits are locked."
        );
      }
      if (paymentStatus === "paid") {
        throw new functions.https.HttpsError(
          "failed-precondition",
          "Paid orders cannot be edited."
        );
      }
      if (String(order.order_source || "staff").toLowerCase() === "app") {
        throw new functions.https.HttpsError(
          "failed-precondition",
          "App orders cannot be edited from the staff panel this way."
        );
      }

      const type = order_type
        ? String(order_type).trim()
        : String(order.order_type || "dineIn");
      if (!["dineIn", "takeaway", "delivery"].includes(type)) {
        throw bad("order_type must be dineIn, takeaway, or delivery.");
      }

      const isDelivery = type === "delivery";
      const now = new Date();

      // Money: recompute if items changed, else keep existing item_total baseline
      const nextItemTotal =
        itemTotal != null ? itemTotal : round2(Number(order.item_total) || 0);
      let nextItems = builtItems != null ? builtItems : order.items || [];

      if (builtItems != null && order.freebie_offer_id) {
        const rewardPlan = getFreebieRewardPlan(builtItems, {
          qualifying_item_id: order.freebie_qualifying_item_id,
          qualifying_item_ids: order.freebie_qualifying_item_ids,
          qualifying_item_sizes: order.freebie_qualifying_item_sizes,
          qualifying_item_quantity:
            order.freebie_qualifying_item_quantity,
          free_item_ids: order.freebie_item_ids,
          free_item_sizes: order.freebie_item_sizes,
        });
        if (!rewardPlan.valid || rewardPlan.rewardCount < 1) {
          throw new functions.https.HttpsError(
            "failed-precondition",
            "This order must keep enough qualifying items to retain its Freebie."
          );
        }

        const existingFreebieItems = new Map(
          (Array.isArray(order.items) ? order.items : [])
            .filter((item) => item?.is_freebie === true)
            .map((item) => [item.product_id, item])
        );
        const rewardItems = [];
        for (const productId of rewardPlan.freeItemIds) {
          const existingItem = existingFreebieItems.get(productId);
          if (existingItem) {
            rewardItems.push({
              ...existingItem,
              quantity: rewardPlan.rewardCount,
              price: 0,
            });
            continue;
          }

          const productSnapshot = await transaction.get(
            db.collection("menu_items").doc(productId)
          );
          if (!productSnapshot.exists) {
            throw new functions.https.HttpsError(
              "failed-precondition",
              "A Freebie item is no longer available."
            );
          }
          const product = productSnapshot.data() || {};
          rewardItems.push({
            product_id: productId,
            name: product.name || "",
            quantity: rewardPlan.rewardCount,
            price: 0,
            size: null,
            notes: `Freebie: ${order.freebie_title || "Promotion"}`,
            spice_level: null,
            add_ons: [],
            is_freebie: true,
            freebie_offer_id: order.freebie_offer_id,
          });
        }
        nextItems = [...builtItems, ...rewardItems];
      }

      const taxes = round2((nextItemTotal * gstPercent) / 100);
      const freeDelivery =
        freeDeliveryAbove > 0 && nextItemTotal >= freeDeliveryAbove;
      const deliveryFee =
        feesOn && isDelivery && !freeDelivery ? round2(deliveryFeeBase) : 0;
      const lateNightFee =
        feesOn &&
        isDelivery &&
        lateNightOn &&
        isLateNight(now, lateNightStart, lateNightEnd)
          ? round2(lateNightFeeValue)
          : 0;
      const longDistanceFee =
        feesOn &&
        isDelivery &&
        longDistanceOn &&
        apply_long_distance_fee === true
          ? round2(longDistanceFeeValue)
          : 0;
      const total = round2(
        nextItemTotal + taxes + deliveryFee + lateNightFee + longDistanceFee
      );

      const updateData = {
        order_type: type,
        table_number:
          type === "dineIn" && table_number != null
            ? String(table_number).trim().slice(0, 20)
            : type === "dineIn"
              ? order.table_number || null
              : null,
        customer_name:
          customer_name != null
            ? String(customer_name || "Walk-in").trim().slice(0, 60) ||
              "Walk-in"
            : order.customer_name || "Walk-in",
        customer_phone:
          customer_phone != null
            ? String(customer_phone || "").trim().slice(0, 20)
            : order.customer_phone || "",
        delivery_address: isDelivery
          ? delivery_address != null
            ? String(delivery_address || "").trim().slice(0, 300)
            : order.delivery_address || ""
          : "",
        notes:
          notes != null
            ? notes
              ? String(notes).trim().slice(0, 500)
              : null
            : order.notes || null,
        items: nextItems,
        item_total: nextItemTotal,
        taxes,
        gst_percent: gstPercent,
        delivery_fee: deliveryFee,
        late_night_fee: lateNightFee,
        long_distance_fee: longDistanceFee,
        total,
        updated_at: admin.firestore.FieldValue.serverTimestamp(),
        last_edited_by: uid,
      };

      transaction.update(orderRef, updateData);

      return {
        id: orderId,
        customer_name: updateData.customer_name,
        customer_phone: updateData.customer_phone,
        delivery_address: updateData.delivery_address,
        status: order.status || "pending",
        order_type: updateData.order_type,
        order_source: order.order_source || "staff",
        table_number: updateData.table_number,
        payment_method: order.payment_method || null,
        payment_status: order.payment_status || "unpaid",
        items: nextItems,
        item_total: nextItemTotal,
        taxes,
        gst_percent: gstPercent,
        delivery_fee: deliveryFee,
        late_night_fee: lateNightFee,
        long_distance_fee: longDistanceFee,
        total,
        notes: updateData.notes,
        created_at:
          order.created_at && order.created_at.toDate
            ? order.created_at.toDate().toISOString()
            : new Date().toISOString(),
        updated_at: now.toISOString(),
      };
    });

    return result;
  });
