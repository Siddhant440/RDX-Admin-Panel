import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/coupon_model.dart';
import '../models/promotion_page.dart';
import 'admin_success_notification_service.dart';

class CouponService {
  CouponService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;
  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('coupons');

  Future<PromotionPage<CouponModel>> fetchCouponPage({String? cursor}) async {
    Query<Map<String, dynamic>> query =
        _col.orderBy(FieldPath.documentId).limit(promotionScreenPageSize);
    if (cursor != null) query = query.startAfter([cursor]);

    final snapshot = await query.get();
    return PromotionPage(
      items: snapshot.docs.map(CouponModel.fromFirestore).toList(),
      cursor: snapshot.docs.isEmpty ? cursor : snapshot.docs.last.id,
      hasMore: snapshot.docs.length == promotionScreenPageSize,
    );
  }

  Future<int> fetchActiveCouponCount({PromotionAudience? audience}) async {
    Query<Map<String, dynamic>> query =
        _col.where('status', isEqualTo: CouponStatus.active.name);
    if (audience != null) {
      query = query.where('audience', isEqualTo: audience.name);
    }
    return (await query.count().get()).count ?? 0;
  }

  Future<List<CouponModel>> fetchCoupons() async {
    final snap = await _col.get();
    final coupons = snap.docs.map(CouponModel.fromFirestore).toList()
      ..sort((a, b) => _compareStartDates(b.startDate, a.startDate));
    return coupons;
  }

  Stream<List<CouponModel>> streamCoupons() {
    return _col.snapshots().map((snapshot) {
      final coupons = snapshot.docs.map(CouponModel.fromFirestore).toList()
        ..sort((a, b) => _compareStartDates(b.startDate, a.startDate));
      return coupons;
    });
  }

  Future<void> createCoupon(CouponModel coupon) async {
    // Use the coupon code as the document ID so the collection
    // shows readable names (e.g. SUMMER60) instead of random IDs.
    await _col.doc(coupon.id).set(coupon.toJson());
    AdminSuccessNotificationService.show('Coupon created successfully.');
  }

  Future<void> updateCoupon(CouponModel coupon) async {
    final data = coupon.toJson();
    data['start_date'] = coupon.startDate == null
        ? FieldValue.delete()
        : Timestamp.fromDate(coupon.startDate!);
    data['end_date'] = coupon.endDate == null
        ? FieldValue.delete()
        : Timestamp.fromDate(coupon.endDate!);
    await _col.doc(coupon.id).set(data, SetOptions(merge: true));
    AdminSuccessNotificationService.show('Coupon updated successfully.');
  }

  Future<void> setActive(
    CouponModel coupon,
    bool isActive,
  ) async {
    final status = !isActive
        ? CouponStatus.inactive
        : coupon.startDate?.isAfter(DateTime.now()) == true
            ? CouponStatus.scheduled
            : CouponStatus.active;
    await _col.doc(coupon.id).update({
      'is_active': isActive,
      'status': status.name,
      'updated_at': FieldValue.serverTimestamp(),
    });
    AdminSuccessNotificationService.show('Coupon status updated successfully.');
  }

  Future<void> deleteCoupon(String id) async {
    await _col.doc(id).delete();
    AdminSuccessNotificationService.show('Coupon deleted successfully.');
  }

  static int _compareStartDates(DateTime? a, DateTime? b) {
    if (a == null) return b == null ? 0 : 1;
    if (b == null) return -1;
    return a.compareTo(b);
  }
}
