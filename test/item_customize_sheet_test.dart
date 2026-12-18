import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/models/menu_item_model.dart';
import 'package:rdx_admin/providers/cart_provider.dart';
import 'package:rdx_admin/screens/order/widgets/item_customize_sheet.dart';

void main() {
  testWidgets('size picker submits the selected size and quantity',
      (tester) async {
    final item = MenuItemModel(
      id: 'momo',
      name: 'Veg Momo',
      description: '',
      category: 'Starters',
      dietaryType: DietaryType.veg,
      sizes: const [
        MenuItemSize(name: 'Half', price: 50),
        MenuItemSize(name: 'Full', price: 100),
      ],
    );

    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: TextButton(
                  onPressed: () => showItemCustomizeSheet(context, item),
                  child: const Text('Open picker'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();

    expect(find.text('Choose your size'), findsOneWidget);
    expect(find.text('Veg'), findsOneWidget);
    expect(find.text('2 OPTIONS'), findsNothing);
    expect(find.text('Selected option'), findsNothing);
    expect(find.text('Selected: Half'), findsNothing);
    expect(find.byIcon(Icons.radio_button_checked_rounded), findsNothing);
    expect(find.text('1'), findsOneWidget);

    await tester.tap(find.text('Full').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Increase quantity'));
    await tester.pumpAndSettle();

    expect(find.text('₹200'), findsOneWidget);
    expect(find.text('Selected: Full'), findsNothing);
    expect(find.text('1'), findsNothing);
    expect(find.text('2'), findsOneWidget);

    await tester.tap(find.text('Add to Cart'));
    await tester.pumpAndSettle();

    final cart = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold)),
      listen: false,
    ).read(cartProvider);
    expect(cart, hasLength(1));
    expect(cart.single.quantity, 2);
    expect(cart.single.size, 'Full');
    expect(cart.single.sizePrice, 100);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold)),
      listen: false,
    );
    container.read(cartProvider.notifier).clear();
    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to Cart'));
    await tester.pumpAndSettle();

    expect(container.read(cartProvider), hasLength(1));
    expect(container.read(cartProvider).single.quantity, 1);
    expect(container.read(cartProvider).single.size, 'Half');
  });
}
