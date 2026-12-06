import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/theme/app_colors.dart';
import 'package:rdx_admin/models/order_model.dart';
import 'package:rdx_admin/screens/order/bill_settlement_screen.dart';
import 'package:rdx_admin/services/razorpay_checkout_result.dart';
import 'package:rdx_admin/services/razorpay_payment_service.dart';

BillSettlementData createBill({
  double deliveryFee = 0,
  double lateNightFee = 0,
  double longDistanceFee = 0,
  double? totalAmount,
  double? paidAmount,
  bool paymentCompleted = false,
  String? paymentMethod,
  String? tableNumber,
  DateTime? receiptDateTime,
  bool isAppOrder = false,
}) {
  return BillSettlementData(
    orderNumber: 'order-1',
    restaurantName: 'RDX',
    orderType: 'Takeaway',
    tableNumber: tableNumber,
    billingMode: 'Takeaway',
    cashier: 'Staff',
    server: 'Staff',
    kitchenName: 'Main Kitchen',
    covers: 1,
    items: const [],
    subtotal: 100,
    taxPercentage: 5,
    deliveryFee: deliveryFee,
    totalAmount: totalAmount,
    lateNightFee: lateNightFee,
    longDistanceFee: longDistanceFee,
    paidAmount: paidAmount,
    paymentMethod: paymentMethod,
    paymentCompleted: paymentCompleted,
    guestName: 'Customer',
    phoneNumber: '',
    sendDigitalReceipt: false,
    invoiceReference: 'order-1',
    receiptDateTime: receiptDateTime ?? DateTime(2026),
    isAppOrder: isAppOrder,
  );
}

Widget _billSettlementScreen(BillSettlementData bill) => DefaultAssetBundle(
      bundle: _ReceiptLogoAssetBundle(),
      child: BillSettlementScreen(bill: bill, onClose: () {}),
    );

class _ReceiptLogoAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    if (key == 'assets/images/logo/rdx_receipt_logo.png') {
      final bytes =
          await File('assets/images/logo/rdx_receipt_logo.png').readAsBytes();
      return ByteData.view(
        bytes.buffer,
        bytes.offsetInBytes,
        bytes.lengthInBytes,
      );
    }
    return rootBundle.load(key);
  }
}

void main() {
  test('bill total includes server-calculated delivery and order fees', () {
    final bill = createBill(
      deliveryFee: 10,
      lateNightFee: 5,
      longDistanceFee: 2,
    );

    expect(bill.total, 122);
  });

  test('paid Razorpay amount stays authoritative on the receipt', () {
    final bill = createBill(
      deliveryFee: 10,
      paidAmount: 117.35,
    ).withFees(lateNightFee: 5, longDistanceFee: 2);

    expect(bill.total, 117.35);
  });

  test('server total and payment completion status are authoritative', () {
    final bill = createBill(totalAmount: 117.35, paymentCompleted: true);

    expect(bill.total, 117.35);
    expect(bill.paymentCompleted, isTrue);
  });

  testWidgets('Razorpay cancellation restores the payment button for retry',
      (tester) async {
    final razorpayService = _CancelledRazorpayPaymentService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          razorpayPaymentServiceProvider.overrideWithValue(razorpayService),
        ],
        child: MaterialApp(
          home: _billSettlementScreen(createBill()),
        ),
      ),
    );

    await tester.ensureVisible(find.text('UPI / Card'));
    await tester.tap(find.text('UPI / Card'));
    await tester.pumpAndSettle();

    for (var attempt = 0; attempt < 2; attempt++) {
      await tester.ensureVisible(find.text('Pay'));
      await tester.tap(find.text('Pay'));
      await tester.pumpAndSettle();
      expect(find.text('Pay'), findsOneWidget);
      expect(find.text('Processing…'), findsNothing);
    }

    expect(razorpayService.attempts, 2);
  });

  testWidgets('payment button has no icon and shows a loader', (tester) async {
    final razorpayService = _PendingRazorpayPaymentService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          razorpayPaymentServiceProvider.overrideWithValue(razorpayService),
        ],
        child: MaterialApp(
          home: _billSettlementScreen(createBill()),
        ),
      ),
    );

    await tester.ensureVisible(find.text('UPI / Card'));
    await tester.tap(find.text('UPI / Card'));
    await tester.pumpAndSettle();

    final continueButton = find.ancestor(
      of: find.text('Pay'),
      matching: find.byWidgetPredicate(
        (widget) => widget is ButtonStyleButton,
      ),
    );
    expect(
      find.descendant(
        of: continueButton,
        matching: find.byIcon(Icons.check_circle_outline),
      ),
      findsNothing,
    );
    await tester.tap(find.text('Pay'));
    await tester.pump();

    expect(find.text('Pay'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    razorpayService.completion.completeError(
      const RazorpayPaymentCancelledException(),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pay'), findsOneWidget);
  });

  testWidgets('order time displays 12-hour AM/PM format', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: _billSettlementScreen(
            createBill(receiptDateTime: DateTime(2026, 12, 3, 23, 9)),
          ),
        ),
      ),
    );

    expect(find.text('03 Dec 26 · 11:09 PM'), findsOneWidget);
  });

  testWidgets('receipt shows the full order ID without a hash prefix',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: _billSettlementScreen(createBill()),
        ),
      ),
    );

    expect(find.text('Order and Billing Details'), findsOneWidget);
    expect(find.text('order-1'), findsNWidgets(2));
    expect(find.text('#order-1'), findsNothing);
    expect(find.text('Customer Name'), findsOneWidget);
    expect(find.text('Guest'), findsNothing);
    expect(find.byKey(const ValueKey('receipt-logo')), findsOneWidget);
    expect(find.byIcon(Icons.restaurant), findsNothing);
  });

  testWidgets('receipt hides the table number only for app orders',
      (tester) async {
    for (final isAppOrder in [false, true]) {
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey('receipt-app-order-$isAppOrder'),
          child: MaterialApp(
            home: _billSettlementScreen(
              createBill(tableNumber: 'T-12', isAppOrder: isAppOrder),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      if (isAppOrder) {
        expect(find.text('Table No.'), findsNothing);
        expect(find.text('T-12'), findsNothing);
      } else {
        expect(find.text('Table No.'), findsOneWidget);
        expect(find.text('T-12'), findsOneWidget);
      }
    }
  });

  testWidgets('app orders do not show POS payment controls', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: _billSettlementScreen(createBill(isAppOrder: true)),
        ),
      ),
    );

    expect(find.text('Payment method'), findsNothing);
    expect(find.text('Pay'), findsNothing);
    expect(find.text('Close'), findsOneWidget);
  });

  testWidgets('paid orders hide payment choices and show green completion',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: _billSettlementScreen(
            createBill(
              paymentCompleted: true,
              paymentMethod: 'cash',
            ),
          ),
        ),
      ),
    );

    expect(find.text('Payment method'), findsNothing);
    expect(find.text('Total due'), findsNothing);
    expect(find.text('Payment completed'), findsOneWidget);
    final successIcons =
        tester.widgetList<Icon>(find.byIcon(Icons.check_circle));
    expect(successIcons, isNotEmpty);
    expect(
      successIcons.every((icon) => icon.color == AppColors.success),
      isTrue,
    );
  });
}

class _CancelledRazorpayPaymentService implements RazorpayPaymentService {
  int attempts = 0;

  @override
  Future<OrderModel> payForExistingStaffOrder({
    required String orderId,
    String? customerName,
    String? customerPhone,
  }) async {
    attempts++;
    throw const RazorpayPaymentCancelledException();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PendingRazorpayPaymentService implements RazorpayPaymentService {
  final Completer<OrderModel> completion = Completer<OrderModel>();

  @override
  Future<OrderModel> payForExistingStaffOrder({
    required String orderId,
    String? customerName,
    String? customerPhone,
  }) =>
      completion.future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
