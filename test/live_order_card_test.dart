import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/models/order_model.dart';
import 'package:rdx_admin/screens/order/widgets/live_order_card.dart';

void main() {
  testWidgets('compact order card footer matches its top action-row gap',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final order = OrderModel(
      id: 'order-1',
      customerName: 'Sid',
      customerPhone: '+918791158024',
      deliveryAddress: '',
      status: OrderStatus.pending,
      total: 1,
      createdAt: DateTime(2026, 11, 30, 11, 49),
      items: const [],
      orderType: OrderType.takeaway,
      paymentStatus: PaymentStatus.unpaid,
      orderSource: OrderSource.app,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              Center(
                child: SizedBox(
                  width: 380,
                  child: LiveOrderCard(
                    order: order,
                    actionText: 'Start Preparing',
                    onAdvance: (_) {},
                    secondaryActionText: 'Pay Now',
                    onSecondaryAction: (_) {},
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final card = tester.getRect(find.byType(LiveOrderCard));
    expect(
      tester
          .getSize(find
              .byKey(const ValueKey('live-order-card-leading-icon-container')))
          .width,
      greaterThanOrEqualTo(30),
    );
    expect(
      tester
          .widget<Icon>(
            find.byKey(const ValueKey('live-order-card-leading-icon')),
          )
          .size,
      greaterThanOrEqualTo(16),
    );
    expect(find.text('0 Items'), findsNothing);
    expect(find.text('App'), findsNothing);
    final actionRow = tester.getRect(
      find
          .ancestor(
            of: find.text('Start Preparing'),
            matching: find.byType(InkWell),
          )
          .first,
    );
    final topGap = tester.getSize(
      find.byKey(const ValueKey('live-order-card-action-row-spacing')),
    );

    expect(card.bottom - actionRow.bottom, closeTo(topGap.height, 1.5));
    expect(tester.takeException(), isNull);
  });
}
