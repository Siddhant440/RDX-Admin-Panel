import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/models/menu_item_model.dart';
import 'package:rdx_admin/providers/cart_provider.dart';
import 'package:rdx_admin/screens/order/widgets/cart_panel.dart';

void main() {
  testWidgets('cart panel shows item count and total without GST',
      (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(cartProvider.notifier).addItem(
          menuItem: MenuItemModel(
            id: 'samosa',
            name: 'Samosa',
            description: '',
            price: 10,
          ),
          quantity: 2,
        );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 420,
              height: 700,
              child: Padding(
                padding: EdgeInsets.all(12),
                child: CartPanel(),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Total items'), findsOneWidget);
    expect(find.text('2'), findsWidgets);
    expect(find.text('Total'), findsOneWidget);
    expect(find.text('₹20.00'), findsNWidgets(2));
    expect(find.textContaining('GST'), findsNothing);
  });
}
