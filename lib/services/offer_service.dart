import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/utils/image_debug_logger.dart';
import '../models/coupon_model.dart';
import '../models/offer_model.dart';
import 'admin_success_notification_service.dart';

class OfferService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('offers');

  Future<List<OfferModel>> fetchOffers() async {
    final snap = await _col.get();
    debugLogImageResponse(
      'offers.get',
      snap.docs.map((doc) => MapEntry(doc.id, doc.data())),
    );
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
