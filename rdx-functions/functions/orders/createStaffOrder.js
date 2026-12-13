/**
 * createStaffOrder — POS / walk-in orders (Admin + Staff).
 *
 * SECURITY (non-negotiable):
 * 1. Client NEVER sends prices, taxes, fee amounts, or totals.
 * 2. All product prices are read from Firestore (menu_items).
 * 3. GST is ALWAYS applied from settings/fees.
 * 4. Delivery / late-night / long-distance fees are controlled ONLY by
 *    settings/fees (fees_enabled master switch + per-fee toggles).
 * 5. Client may only send apply_long_distance_fee: true|false, and it is
 *    honoured only if the server toggle long_distance_delivery is ON.
 * 6. Order document is written only by this function (Admin SDK).
 */

"use strict";

const functions = require("firebase-functions");
const admin = require("firebase-admin");
const { requireRestaurantUser } = require("../auth/roles");
const { generateOrderId } = require("./orderId");
const { getFreebieRewardPlan } = require("./freebieRewards");
const { calculatePromotionDiscount } = require("./promotionPricing");
const { calculateOrderTotals } = require("./orderTotals");
const razorpayPayments = require("./razorpayPayments");

const db = admin.firestore();

function toDate(value) {
  if (!value) return null;
  if (value.toDate && typeof value.toDate === "function") return value.toDate();
  if (value instanceof Date) return value;
  const parsed = Date.parse(value);
  return isNaN(parsed) ? null : new Date(parsed);
}

/** Returns true when the promotion may be used on [channel] ("app" | "pos"). */
function isPromotionUsable(doc, channel, now) {
  if (!doc || typeof doc !== "object") return { ok: false, message: "Invalid promotion." };
  const n = now || new Date();

  // Explicit off switch
  if (doc.is_active === false || doc.isActive === false) {
    return { ok: false, message: "This promotion is not active." };
  }

  const status = (doc.status || "active").toString().toLowerCase();
  if (status !== "active") {
    return { ok: false, message: "This promotion is not active." };
  }

  // Audience: missing = legacy → allowed on both channels during migration
  const audience = (doc.audience || doc.scope || doc.target || "")
    .toString()
    .trim()
    .toLowerCase();
  if (audience) {
    const isPos = audience === "pos" || audience === "staff" || audience === "admin";
    const isApp = audience === "app" || audience === "customer" || audience === "user";
    if (channel === "app" && isPos) {
      return { ok: false, message: "This promotion is only available on Live POS." };
    }
    if (channel === "pos" && isApp) {
      return { ok: false, message: "This promotion is only available in the User App." };
    }
  }

  const start = toDate(doc.start_date || doc.startDate);
  const end = toDate(doc.end_date || doc.endDate);
  if (start && n < start) {
    return { ok: false, message: "This promotion is not active yet." };
  }
  // End date is optional — only reject when present and past
  if (end && n > end) {
    return { ok: false, message: "This promotion has expired." };
  }

  return { ok: true };
}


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

/** Minutes since midnight in IST (UTC+5:30). Cloud Functions run in UTC. */
function istMinutes(date) {
  const ist = new Date(date.getTime() + (5 * 60 + 30) * 60 * 1000);
  return ist.getUTCHours() * 60 + ist.getUTCMinutes();
}

/** Late-night window check in IST (supports overnight, e.g. 22:00–06:00). */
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

/** Strict: unknown size or missing/zero price is rejected, never free. */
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

/** Add-ons are stored as names only; the server never trusts client prices. */
function sanitizeAddOns(raw) {
  if (raw == null) return [];
  if (!Array.isArray(raw) || raw.length > MAX_ADDONS) {
    throw bad(`add_ons must be an array of at most ${MAX_ADDONS}.`);
  }
  return raw
    .map((a) => {
      const name =
        typeof a === "string" ? a : a && typeof a.name === "string" ? a.name : "";
      return { name: name.trim().slice(0, 40) };
    })
    .filter((a) => a.name);
}

// APP: ADMIN APP — restaurant staff/POS order creation.
exports.createStaffOrder = functions
  .region("us-central1")
  .runWith({ secrets: razorpayPayments.secrets })
  .https.onCall(async (data, context) => {
    const { uid } = requireRestaurantUser(context);
    const paymentIntent = data && data.payment_intent === true;
    if (paymentIntent && data.payment_method != null) {
      throw bad("Do not send payment_method when starting Razorpay checkout.");
    }

    // Reject any client attempt to push money fields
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
          `Client is not allowed to send "${key}". All amounts are calculated server-side from settings/fees and menu_items.`
        );
      }
    }

    const {
      items = [],
      order_type = "dineIn",
      table_number = null,
      customer_name = "Walk-in",
      customer_phone = "",
      delivery_address = "",
      notes = null,
      coupon_code = null,
      offer_id = null,
      freebie_offer_id = null,
      payment_method = null,
      apply_long_distance_fee = false,
    } = data || {};

    if (!Array.isArray(items) || items.length === 0) {
      throw bad("Order must contain at least one item.");
    }
    if (items.length > MAX_LINES) {
      throw bad(`An order can have at most ${MAX_LINES} items.`);
    }

    const type = String(order_type).trim();
    if (!["dineIn", "takeaway", "delivery"].includes(type)) {
      throw bad("order_type must be dineIn, takeaway, or delivery.");
    }

    // ── Fees: ONE source of truth — settings/fees ─────────────────────────
    const feesSnap = await db.collection("settings").doc("fees").get();
    const fees = feesSnap.exists ? feesSnap.data() || {} : {};

    const gstPercent = Math.min(100, Math.max(0, Number(fees.gst_percent) || 0));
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

    // Master switch gates delivery / late-night / long-distance. GST never.
    const feesOn = fees.fees_enabled !== false;
    const lateNightOn = fees.late_night_delivery === true;
    const longDistanceOn = fees.long_distance_delivery === true;

    // ── Line items: server prices from menu_items ─────────────────────────
    let itemTotal = 0;
    const orderItems = [];
    const productsById = new Map();

    for (const line of items) {
      if (!line || typeof line !== "object") {
        throw bad("Invalid item.");
      }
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
      if (size != null && typeof size !== "string") {
        throw bad("size must be a string.");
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
      productsById.set(productId, product);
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

      orderItems.push({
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

    // ── Apply fees (server clock + settings only) ─────────────────────────
    const now = new Date();
    const isDelivery = type === "delivery";
    let freebieOfferRef = null;
    let resolvedFreebieOfferId = null;
    let freebieOfferConfig = null;

    if (freebie_offer_id != null && String(freebie_offer_id).trim()) {
      if (typeof freebie_offer_id !== "string") {
        throw bad("freebie_offer_id must be a string.");
      }
      resolvedFreebieOfferId = String(freebie_offer_id).trim();
      if (resolvedFreebieOfferId.includes("/")) {
        throw bad("freebie_offer_id is invalid.");
      }

      const offerSnapshot = await db
        .collection("offers")
        .doc(resolvedFreebieOfferId)
        .get();
      if (!offerSnapshot.exists) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          "Freebie offer not found."
        );
      }
      const offer = offerSnapshot.data() || {};
      if (offer.offer_type !== "freebie" && offer.is_freebie !== true) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          "This promotion does not contain free items."
        );
      }

      const usable = isPromotionUsable(offer, "pos", now);
      if (!usable.ok) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          usable.message
        );
      }

      const usageLimit = Number(offer.usage_limit ?? offer.usageLimit ?? 0);
      const usageCount = Number(offer.usage_count ?? offer.usageCount ?? 0);
      if (usageLimit > 0 && usageCount >= usageLimit) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          "This Freebie has reached its usage limit."
        );
      }

      const minimumOrderValue = Number(
        offer.min_order_value ?? offer.minOrderValue ?? 0
      ) || 0;
      if (itemTotal < minimumOrderValue) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          `Minimum order value for this Freebie is ₹${minimumOrderValue}.`
        );
      }

      const rewardPlan = getFreebieRewardPlan(orderItems, offer);
      if (!rewardPlan.valid) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          "This Freebie has an invalid reward setup."
        );
      }
      if (rewardPlan.rewardCount < 1) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          `Add at least ${rewardPlan.qualifyingItemQuantity} of the qualifying item to claim this Freebie.`
        );
      }

      freebieOfferConfig = {
        title: String(offer.title || "Promotion").slice(0, 100),
        qualifyingItemId: rewardPlan.qualifyingItemId,
        qualifyingItemIds: rewardPlan.qualifyingItemIds,
        qualifyingItemSizes: rewardPlan.qualifyingItemSizes,
        qualifyingItemQuantity: rewardPlan.qualifyingItemQuantity,
        freeItemIds: rewardPlan.freeItemIds,
        freeItemSizes: rewardPlan.freeItemSizes,
      };

      for (const [index, productId] of rewardPlan.freeItemIds.entries()) {
        const productSnapshot = await db
          .collection("menu_items")
          .doc(productId)
          .get();
        if (!productSnapshot.exists) {
          throw new functions.https.HttpsError(
            "failed-precondition",
            "A Freebie item is no longer available."
          );
        }
        const product = productSnapshot.data() || {};
        if (product.is_available === false || product.available === false) {
          throw new functions.https.HttpsError(
            "failed-precondition",
            `${product.name || "A Freebie item"} is currently unavailable.`
          );
        }
        const freeItemSize =
          rewardPlan.freeItemSizes[index] || null;
        if (
          Array.isArray(product.sizes) &&
          product.sizes.length > 0 &&
          (!freeItemSize ||
            !product.sizes.some(
              (size) =>
                String(size?.name || "").trim() === freeItemSize
            ))
        ) {
          throw new functions.https.HttpsError(
            "failed-precondition",
            `${product.name || "A Freebie item"} has an invalid size.`
          );
        }
        orderItems.push({
          product_id: productId,
          name: product.name || "",
          quantity: rewardPlan.rewardCount,
          price: 0,
          size: freeItemSize,
          notes: `Freebie: ${String(offer.title || "Promotion").slice(0, 100)}`,
          spice_level: null,
          add_ons: [],
          is_freebie: true,
          freebie_offer_id: resolvedFreebieOfferId,
        });
      }
      freebieOfferRef = offerSnapshot.ref;
    }

    // Apply one server-validated discount promotion; freebie bundles are
    // independently claimable alongside either a coupon or discount offer.
    if (coupon_code && offer_id) {
      throw bad("Apply either a coupon or an offer, not both.");
    }

    let couponRef = null;
    let offerRef = null;
    let resolvedOfferId = null;
    let couponDiscount = 0;

    let resolvedCouponCode = coupon_code
      ? String(coupon_code).trim().toUpperCase().slice(0, 100)
      : null;
    if (resolvedCouponCode) {
      const couponQuery = await db
        .collection("coupons")
        .where("code", "==", resolvedCouponCode)
        .limit(1)
        .get();
      if (couponQuery.empty) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          "Invalid or expired coupon code."
        );
      }
      couponRef = couponQuery.docs[0].ref;
      const coupon = couponQuery.docs[0].data() || {};
      const usable = isPromotionUsable(coupon, "pos", now);
      if (!usable.ok) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          usable.message
        );
      }

      const usageLimit = Number(
        coupon.usage_limit ?? coupon.usageLimit ?? 0
      );
      const usageCount = Number(
        coupon.usage_count ?? coupon.usageCount ?? 0
      );
      if (usageLimit > 0 && usageCount >= usageLimit) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          "This coupon has reached its usage limit."
        );
      }

      const categoryValues = [
        coupon.applicable_categories,
        coupon.applicableCategories,
        coupon.applicable_category_ids,
        coupon.applicableCategoryIds,
        coupon.applicable_category_id,
        coupon.applicableCategoryId,
        coupon.applicable_category,
        coupon.applicableCategory,
        coupon.category_id,
        coupon.categoryId,
      ].flatMap((value) =>
        Array.isArray(value) ? value : value == null ? [] : [value]
      );
      const categoryScopes = [
        ...new Set(categoryValues.flatMap((category) => {
          if (typeof category === "string") {
            return [category.trim()].filter(Boolean);
          }
          if (category && typeof category === "object") {
            return [
              category.id ||
                category.category_id ||
                category.categoryId ||
                category.value,
              category.name || category.category_name,
            ]
              .filter((scope) => typeof scope === "string")
              .map((scope) => scope.trim())
              .filter(Boolean);
          }
          return [];
        })),
      ];
      const applicableSubCategoryId = String(
        coupon.applicable_sub_category_id ||
          coupon.applicableSubCategoryId ||
          ""
      ).trim();
      const applicableSubCategoryScopes = [
        coupon.applicable_sub_categories,
        coupon.applicableSubCategories,
      ]
        .flatMap((value) =>
          Array.isArray(value) ? value : value == null ? [] : [value]
        )
        .flatMap((scope) => {
          if (typeof scope === "string") return [scope.trim()].filter(Boolean);
          if (scope && typeof scope === "object") {
            return [
              scope.id ||
                scope.subcategory_id ||
                scope.subCategoryId ||
                scope.value,
              scope.name || scope.subcategory_name,
            ]
              .filter((value) => typeof value === "string")
              .map((value) => value.trim())
              .filter(Boolean);
          }
          return [];
        });
      const applicableItemId = String(
        coupon.applicable_item_id || coupon.applicableItemId || ""
      ).trim();
      const eligibleItems = orderItems.filter((item) => {
        const product = productsById.get(item.product_id) || {};
        const categoryId = String(
          product.primary_category_id || product.primaryCategoryId || ""
        ).trim();
        const categoryName = String(product.category || "").trim();
        const subCategoryId = String(
          product.sub_category_id || product.subCategoryId || ""
        ).trim();
        const subCategory = String(
          product.sub_category ||
            product.subCategory ||
            product.subcategory ||
            ""
        ).trim();
        return (
          (!categoryScopes.length ||
            categoryScopes.some((scope) =>
              categoryId === scope ||
              categoryName.toLowerCase() === scope.toLowerCase()
            )) &&
          (!applicableSubCategoryId ||
            subCategoryId === applicableSubCategoryId ||
            subCategory.toLowerCase() ===
              applicableSubCategoryId.toLowerCase()) &&
          (!applicableSubCategoryScopes.length ||
            applicableSubCategoryScopes.some((scope) =>
              subCategoryId === scope ||
              subCategory.toLowerCase() === scope.toLowerCase()
            )) &&
          (!applicableItemId || item.product_id === applicableItemId)
        );
      });
      const eligibleSubtotal = eligibleItems.reduce(
        (sum, item) => sum + item.price * item.quantity,
        0
      );
      if (
        (categoryScopes.length ||
          applicableSubCategoryId ||
          applicableSubCategoryScopes.length ||
          applicableItemId) &&
        eligibleSubtotal <= 0
      ) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          "This coupon does not apply to any items in your order."
        );
      }
      const minOrder = Number(
        coupon.min_order_value ?? coupon.minOrderValue ?? 0
      ) || 0;
      if (eligibleSubtotal < minOrder) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          `Minimum order value for this coupon is ₹${minOrder}.`
        );
      }
      couponDiscount = round2(calculatePromotionDiscount({
        discountType: coupon.discount_type || coupon.discountType || "flat",
        discountValue: coupon.discount_value ?? coupon.discountValue ?? 0,
        maxDiscount: coupon.max_discount ?? coupon.maxDiscount,
        eligibleSubtotal,
      }));
    } else if (offer_id) {
      if (typeof offer_id !== "string") {
        throw bad("offer_id must be a string.");
      }
      resolvedOfferId = offer_id.trim();
      if (!resolvedOfferId || resolvedOfferId.includes("/")) {
        throw bad("offer_id is invalid.");
      }
      if (resolvedOfferId === resolvedFreebieOfferId) {
        throw bad("A Freebie cannot also be applied as a discount offer.");
      }
      const offerSnapshot = await db
        .collection("offers")
        .doc(resolvedOfferId)
        .get();
      if (!offerSnapshot.exists) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          "Offer not found."
        );
      }
      const offer = offerSnapshot.data() || {};
      offerRef = offerSnapshot.ref;
      if (offer.offer_type === "freebie" || offer.is_freebie === true) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          "Select a discount offer, not a Freebie."
        );
      }
      const usable = isPromotionUsable(offer, "pos", now);
      if (!usable.ok) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          usable.message
        );
      }
      const usageLimit = Number(
        offer.usage_limit ?? offer.usageLimit ?? 0
      );
      const usageCount = Number(
        offer.usage_count ?? offer.usageCount ?? 0
      );
      if (usageLimit > 0 && usageCount >= usageLimit) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          "This offer has reached its usage limit."
        );
      }

      const applicableItemId = String(
        offer.applicable_item_id || offer.applicableItemId || ""
      ).trim();
      const applicableSubCategoryId = String(
        offer.applicable_sub_category_id ||
          offer.applicableSubCategoryId ||
          ""
      ).trim();
      const eligibleItems = orderItems.filter((item) => {
        if (applicableItemId) return item.product_id === applicableItemId;
        if (!applicableSubCategoryId) return true;
        const product = productsById.get(item.product_id) || {};
        const subCategoryId = String(
          product.sub_category_id || product.subCategoryId || ""
        ).trim();
        const subCategory = String(
          product.sub_category ||
            product.subCategory ||
            product.subcategory ||
            ""
        ).trim().toLowerCase();
        return (
          subCategoryId === applicableSubCategoryId ||
          subCategory === applicableSubCategoryId.toLowerCase()
        );
      });
      const eligibleSubtotal = eligibleItems.reduce(
        (sum, item) => sum + item.price * item.quantity,
        0
      );
      if (
        (applicableItemId || applicableSubCategoryId) &&
        eligibleSubtotal <= 0
      ) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          "This offer does not apply to any items in your order."
        );
      }
      const minOrder = Number(
        offer.min_order_value ?? offer.minOrderValue ?? 0
      ) || 0;
      if (eligibleSubtotal < minOrder) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          `Minimum order value for this offer is ₹${minOrder}.`
        );
      }
      couponDiscount = round2(calculatePromotionDiscount({
        discountType: offer.discount_type || offer.discountType || "flat",
        discountValue: offer.discount_value ?? offer.discountValue ?? 0,
        maxDiscount: offer.max_discount ?? offer.maxDiscount,
        maxOrderValue: offer.max_order_value ?? offer.maxOrderValue,
        eligibleSubtotal,
      }));
    }

    const freeDelivery = freeDeliveryAbove > 0 && itemTotal >= freeDeliveryAbove;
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

    const { taxes, total } = calculateOrderTotals({
      itemTotal,
      gstPercent,
      couponDiscount,
      deliveryFee,
      lateNightFee,
      longDistanceFee,
    });

    const method = paymentIntent
      ? "online"
      : payment_method
      ? String(payment_method).toLowerCase().trim()
      : null;
    if (method && !["cash", "upi", "card", "online"].includes(method)) {
      throw bad("payment_method must be cash, upi, or card.");
    }
    if (method === "online" && !paymentIntent) {
      throw bad("Online payment must use the Razorpay payment flow.");
    }

    const base = {
      customer_id: null,
      customer_name:
        String(customer_name || "Walk-in").trim().slice(0, 60) || "Walk-in",
      customer_phone: String(customer_phone || "").trim().slice(0, 20),
      delivery_address: isDelivery
        ? String(delivery_address || "").trim().slice(0, 300)
        : "",
      status: "pending",
      order_type: type,
      order_source: "staff",
      table_number:
        type === "dineIn" && table_number
          ? String(table_number).trim().slice(0, 20)
          : null,
      payment_method: method,
      payment_status: method && !paymentIntent ? "paid" : "unpaid",
      items: orderItems,
      item_total: itemTotal,
      taxes,
      gst_percent: gstPercent,
      delivery_fee: deliveryFee,
      late_night_fee: lateNightFee,
      long_distance_fee: longDistanceFee,
      total,
      notes: notes ? String(notes).trim().slice(0, 500) : null,
      coupon_code: resolvedCouponCode,
      coupon_discount: couponDiscount,
      offer_id: resolvedOfferId,
      freebie_offer_id: resolvedFreebieOfferId,
      freebie_title: freebieOfferConfig?.title || null,
      freebie_qualifying_item_id:
        freebieOfferConfig?.qualifyingItemId || null,
      freebie_qualifying_item_ids:
        freebieOfferConfig?.qualifyingItemIds || null,
      freebie_qualifying_item_sizes:
        freebieOfferConfig?.qualifyingItemSizes || null,
      freebie_qualifying_item_quantity:
        freebieOfferConfig?.qualifyingItemQuantity || null,
      freebie_item_ids: freebieOfferConfig?.freeItemIds || [],
      freebie_item_sizes: freebieOfferConfig?.freeItemSizes || [],
      created_by: uid,
      created_at: admin.firestore.FieldValue.serverTimestamp(),
      updated_at: admin.firestore.FieldValue.serverTimestamp(),
    };

    if (paymentIntent) {
      const promotionRefs = [couponRef, offerRef, freebieOfferRef].filter(
        Boolean
      );
      if (
        new Set(promotionRefs.map((ref) => ref.path)).size !==
        promotionRefs.length
      ) {
        throw bad("A promotion cannot be applied more than once.");
      }

      const paymentDraftRef = db.collection("staff_payment_drafts").doc();
      const gatewayOrder = await razorpayPayments.createStaffGatewayOrder({
        paymentDraftId: paymentDraftRef.id,
        total,
      });
      const now = admin.firestore.Timestamp.now();
      const orderData = {
        ...base,
        payment_method: "online",
        payment_status: "unpaid",
        created_at: now,
        updated_at: now,
      };
      await paymentDraftRef.create({
        created_by: uid,
        created_at: now,
        updated_at: now,
        status: "pending",
        razorpay_order_id: gatewayOrder.razorpay_order_id,
        order_data: orderData,
        promotion_refs: promotionRefs.map((ref) => ({
          collection: ref.parent.id,
          id: ref.id,
        })),
      });
      return {
        payment_draft_id: paymentDraftRef.id,
        ...gatewayOrder,
      };
    }

    let orderRef;
    for (let attempt = 0; attempt < 5; attempt++) {
      orderRef = db.collection("orders").doc(generateOrderId());
      try {
        const promotionRefs = [
          couponRef,
          offerRef,
          freebieOfferRef,
        ].filter(Boolean);
        if (promotionRefs.length > 1 &&
            new Set(promotionRefs.map((ref) => ref.path)).size !==
              promotionRefs.length) {
          throw bad("A promotion cannot be applied more than once.");
        }

        if (promotionRefs.length) {
          await db.runTransaction(async (transaction) => {
            const snapshots = await Promise.all(
              promotionRefs.map((ref) => transaction.get(ref))
            );
            for (let index = 0; index < promotionRefs.length; index++) {
              const ref = promotionRefs[index];
              const snapshot = snapshots[index];
              if (!snapshot.exists) {
                throw new functions.https.HttpsError(
                  "failed-precondition",
                  "A selected promotion no longer exists."
                );
              }
              const promotion = snapshot.data() || {};
              const isFreebieRef = ref.path === freebieOfferRef?.path;
              const isDiscountOfferRef = ref.path === offerRef?.path;
              if (
                isFreebieRef &&
                promotion.offer_type !== "freebie" &&
                promotion.is_freebie !== true
              ) {
                throw new functions.https.HttpsError(
                  "failed-precondition",
                  "This promotion no longer contains free items."
                );
              }
              if (
                isDiscountOfferRef &&
                (promotion.offer_type === "freebie" ||
                  promotion.is_freebie === true)
              ) {
                throw new functions.https.HttpsError(
                  "failed-precondition",
                  "This offer is no longer a discount offer."
                );
              }
              if (
                ref.path === couponRef?.path &&
                String(promotion.code || "").trim().toUpperCase() !==
                  resolvedCouponCode
              ) {
                throw new functions.https.HttpsError(
                  "failed-precondition",
                  "This coupon code has changed."
                );
              }
              const usable = isPromotionUsable(promotion, "pos", new Date());
              if (!usable.ok) {
                throw new functions.https.HttpsError(
                  "failed-precondition",
                  usable.message
                );
              }
              const usageLimit = Number(
                promotion.usage_limit ?? promotion.usageLimit ?? 0
              );
              const usageCount = Number(
                promotion.usage_count ?? promotion.usageCount ?? 0
              );
              if (usageLimit > 0 && usageCount >= usageLimit) {
                const label = isFreebieRef
                  ? "Freebie"
                  : isDiscountOfferRef
                    ? "Offer"
                    : "Coupon";
                throw new functions.https.HttpsError(
                  "failed-precondition",
                  `This ${label} has reached its usage limit.`
                );
              }
              transaction.update(ref, {
                usage_count: usageCount + 1,
                updated_at: admin.firestore.FieldValue.serverTimestamp(),
              });
            }
            transaction.create(orderRef, base);
          });
        } else {
          await orderRef.create(base);
        }
        break;
      } catch (e) {
        const collision = e.code === 6 || e.code === "already-exists";
        if (!collision || attempt === 4) throw e;
      }
    }

    return {
      id: orderRef.id,
      customer_name: base.customer_name,
      customer_phone: base.customer_phone,
      delivery_address: base.delivery_address,
      status: base.status,
      order_type: base.order_type,
      order_source: base.order_source,
      table_number: base.table_number,
      payment_method: base.payment_method,
      payment_status: base.payment_status,
      items: orderItems,
      item_total: itemTotal,
      coupon_discount: couponDiscount,
      coupon_code: resolvedCouponCode,
      offer_id: resolvedOfferId,
      taxes,
      gst_percent: gstPercent,
      delivery_fee: deliveryFee,
      late_night_fee: lateNightFee,
      long_distance_fee: longDistanceFee,
      total,
      notes: base.notes,
      freebie_offer_id: resolvedFreebieOfferId,
      created_at: now.toISOString(),
      updated_at: now.toISOString(),
    };
  });
