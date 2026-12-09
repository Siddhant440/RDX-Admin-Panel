import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/theme/app_colors.dart';
import 'package:rdx_admin/widgets/dialogs/category_dialog.dart';

Future<void> _openCategoryDialog(
  WidgetTester tester, {
  bool includeType = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => CategoryEntryDialog.show<List<String>>(
                context,
                title: 'Create Category',
                nameLabel: 'Category Name *',
                nameHint: 'Enter category name',
                subItemsLabel: 'Subcategories (optional)',
                subItemHintBuilder: (_) => 'Add a subcategory and press Add',
                selectionLabel: includeType ? 'Category Type' : null,
                selectionOptions:
                    includeType ? const ['Main', 'Side'] : const [],
                initialSelection: includeType ? 'Side' : null,
                saveButtonLabel: 'Done',
                onSave: (_, subcategories) async => subcategories,
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('category type appears before the category name', (tester) async {
    await _openCategoryDialog(tester, includeType: true);

    final typePosition = tester.getTopLeft(find.text('Category Type').first).dy;
    final namePosition =
        tester.getTopLeft(find.text('Category Name *').first).dy;
    expect(typePosition, lessThan(namePosition));
  });

  testWidgets('category can be saved without subcategories', (tester) async {
    await _openCategoryDialog(tester);
    await tester.enterText(find.byType(TextFormField).first, 'Drinks');
    await tester.pump();

    final doneButton = find.widgetWithText(ElevatedButton, 'Done');
    expect(tester.widget<ElevatedButton>(doneButton).onPressed, isNotNull);

    await tester.tap(doneButton);
    await tester.pumpAndSettle();
  });

  testWidgets('unadded subcategory text disables Done until cleared or added',
      (tester) async {
    await _openCategoryDialog(tester);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.first, 'Drinks');
    await tester.enterText(fields.at(1), 'Tea');
    await tester.pump();

    final doneButton = find.widgetWithText(ElevatedButton, 'Done');
    expect(tester.widget<ElevatedButton>(doneButton).onPressed, isNull);

    await tester.enterText(fields.at(1), '');
    await tester.pump();
    expect(tester.widget<ElevatedButton>(doneButton).onPressed, isNotNull);

    await tester.enterText(fields.at(1), 'Tea');
    await tester.pump();
    expect(tester.widget<ElevatedButton>(doneButton).onPressed, isNull);

    await tester.tap(find.byTooltip('Add subcategory'));
    await tester.pump();
    expect(tester.widget<ElevatedButton>(doneButton).onPressed, isNotNull);
  });

  testWidgets(
      'subcategory tags use inventory filter styling and can be removed',
      (tester) async {
    await _openCategoryDialog(tester);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.first, 'Drinks');
    await tester.enterText(fields.at(1), 'Tea');
    await tester.pump();
    await tester.tap(find.byTooltip('Add subcategory'));
    await tester.pump();

    final tagContext = tester.element(find.text('Tea'));
    final colors = AppColors.of(tagContext);
    final tagContainer = tester.widget<Container>(
      find
          .ancestor(
            of: find.text('Tea'),
            matching: find.byType(Container),
          )
          .first,
    );
    final decoration = tagContainer.decoration! as BoxDecoration;
    expect(decoration.color, colors.surface);
    expect(decoration.border!.top.color, colors.border);
    expect(decoration.borderRadius, isA<BorderRadius>());
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    expect(find.text('Tea'), findsNothing);
  });
}
