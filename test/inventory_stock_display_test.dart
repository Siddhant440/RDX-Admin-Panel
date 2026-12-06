import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/models/inventory_item_model.dart';
import 'package:rdx_admin/screens/inventory/widgets/inventory_stock_display.dart';

void main() {
  const item = InventoryItemModel(
    id: 'paneer',
    name: 'Paneer',
    quantity: 10,
    minRequired: 5,
    unit: 'KG',
  );

  testWidgets('use variance shows the remaining stock result', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: InventoryStockVariancePreview(
            item: item,
            addedQuantity: 0,
            usedQuantity: 5,
          ),
        ),
      ),
    );

    expect(find.text('-5 KG'), findsOneWidget);
    expect(find.text('(5 KG remains)'), findsOneWidget);
  });

  testWidgets('add variance shows the resulting stock total', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: InventoryStockVariancePreview(
            item: item,
            addedQuantity: 5,
            usedQuantity: 0,
          ),
        ),
      ),
    );

    expect(find.text('+5 KG'), findsOneWidget);
    expect(find.text('(15 KG total)'), findsOneWidget);
  });

  testWidgets('combined variance shows net and resulting stock',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: InventoryStockVariancePreview(
            item: item,
            addedQuantity: 8,
            usedQuantity: 5,
          ),
        ),
      ),
    );

    expect(find.text('+3 KG'), findsOneWidget);
    expect(find.text('(13 KG remains)'), findsOneWidget);
  });

  testWidgets('use variance is invalid when it exceeds current stock',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: InventoryStockVariancePreview(
            item: item,
            addedQuantity: 0,
            usedQuantity: 11,
          ),
        ),
      ),
    );

    expect(find.text('Invalid'), findsOneWidget);
  });

  test('quantity input accepts decimals and rejects symbols or extra decimals',
      () {
    final formatter = inventoryQuantityInputFormatter();
    const oldValue = TextEditingValue(text: '5');

    expect(
      formatter
          .formatEditUpdate(
            oldValue,
            const TextEditingValue(text: '5.25'),
          )
          .text,
      '5.25',
    );
    expect(
      formatter
          .formatEditUpdate(
            oldValue,
            const TextEditingValue(text: '5+'),
          )
          .text,
      '5',
    );
    expect(
      formatter
          .formatEditUpdate(
            oldValue,
            const TextEditingValue(text: '5.2.5'),
          )
          .text,
      '5',
    );
  });

  testWidgets('stock status badge distinguishes inventory states',
      (tester) async {
    for (final (status, label) in [
      (StockStatus.critical, 'Critical'),
      (StockStatus.outOfStock, 'Out of stock'),
      (StockStatus.inStock, 'In stock'),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InventoryStockStatusBadge(status: status),
          ),
        ),
      );

      expect(find.text(label), findsOneWidget);
    }
  });
}
