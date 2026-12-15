import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/coupon_model.dart';
import '../models/offer_model.dart';
import '../models/promotion_page.dart';
import 'admin_success_notification_service.dart';

class OfferService {
  OfferService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;
  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('offers');

  Future<PromotionPage<OfferModel>> fetchOfferPage({String? cursor}) async {
    Query<Map<String, dynamic>> query =
        _col.orderBy(FieldPath.documentId).limit(promotionScreenPageSize);
    if (cursor != null) query = query.startAfter([cursor]);

    final snapshot = await query.get();
    return PromotionPage(
      items: snapshot.docs.map(OfferModel.fromFirestore).toList(),
      cursor: snapshot.docs.isEmpty ? cursor : snapshot.docs.last.id,
      hasMore: snapshot.docs.length == promotionScreenPageSize,
    );
  }

  Future<({int offers, int freebies})> fetchActiveOfferCounts({
    PromotionAudience? audience,
  }) async {
    Query<Map<String, dynamic>> query =
        _col.where('status', isEqualTo: CouponStatus.active.name);
    if (audience != null) {
      query = query.where('audience', isEqualTo: audience.name);
    }
    final counts = await Future.wait([
      query.count().get(),
      query.where('offer_type', isEqualTo: 'freebie').count().get(),
    ]);
    final freebies = counts[1].count ?? 0;
    return (
      offers: (counts[0].count ?? 0) - freebies,
      freebies: freebies,
    );
  }

  Future<List<OfferModel>> fetchOffers() async {
    final snap = await _col.get();
    final offers = snap.docs.map(OfferModel.fromFirestore).toList()
      ..sort((a, b) => _compareStartDates(b.startDate, a.startDate));
    return offers;
  }

  Future<void> createOffer(OfferModel offer) async {
    final docId = offer.id.isEmpty ? _col.doc().id : offer.id;
    final data = offer.toJson();
    data['created_at'] = FieldValue.serverTimestamp();
    await _col.doc(docId).set(data);
    AdminSuccessNotificationService.show('Offer created successfully.');
  }

  Future<void> updateOffer(OfferModel offer) async {
    final docId = offer.id.isEmpty ? _col.doc().id : offer.id;
    final data = offer.toJson();
    data['created_at'] = FieldValue.serverTimestamp();
    data['start_date'] = offer.startDate == null
        ? FieldValue.delete()
        : Timestamp.fromDate(offer.startDate!);
    data['end_date'] = offer.endDate == null
        ? FieldValue.delete()
        : Timestamp.fromDate(offer.endDate!);
    await _col.doc(docId).set(data, SetOptions(merge: true));
    AdminSuccessNotificationService.show('Offer updated successfully.');
  }

  Future<void> setActive(OfferModel offer, bool isActive) async {
    final status = !isActive
        ? CouponStatus.inactive
        : offer.startDate?.isAfter(DateTime.now()) == true
            ? CouponStatus.scheduled
            : CouponStatus.active;
    await _col.doc(offer.id).update({
      'is_active': isActive,
      'status': status.name,
      'updated_at': FieldValue.serverTimestamp(),
    });
    AdminSuccessNotificationService.show('Offer status updated successfully.');
  }

  Future<void> deleteOffer(String id) async {
    if (id.trim().isEmpty) return;
    await _col.doc(id).delete();
    AdminSuccessNotificationService.show('Offer deleted successfully.');
  }

  static int _compareStartDates(DateTime? a, DateTime? b) {
    if (a == null) return b == null ? 0 : 1;
    if (b == null) return -1;
    return a.compareTo(b);
  }
}
