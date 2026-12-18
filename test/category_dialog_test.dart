import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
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

Future<void> _openEditCategoryDialog(
  WidgetTester tester, {
  required List<String> subcategories,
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
                editTitle: 'Edit Category',
                nameLabel: 'Category Name *',
                nameHint: 'Enter category name',
                initialName: 'Drinks',
                initialSubItems: subcategories,
                subItemsLabel: 'Subcategories (optional)',
                subItemHintBuilder: (_) => 'Add a subcategory and press Add',
                onSave: (_, values) async => values,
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
      'subcategory tags can be edited or removed with separated actions',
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
    expect(find.byIcon(Icons.edit_outlined), findsOneWidget);
    final editAction = tester.getRect(find.byTooltip('Edit Tea'));
    final removeAction = tester.getRect(find.byTooltip('Remove Tea'));
    expect(removeAction.left - editAction.right, greaterThanOrEqualTo(8));

    await tester.tapAt(editAction.center);
    await tester.pump();
    final editField = find.byType(TextField).last;
    await tester.enterText(editField, 'Herbal Tea');
    final subcategoryDialog = find.ancestor(
      of: find.text('Edit Subcategory'),
      matching: find.byType(Dialog),
    );
    await tester.tap(
      find.descendant(
        of: subcategoryDialog,
        matching: find.widgetWithText(ElevatedButton, 'Done'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tea'), findsNothing);
    expect(find.text('Herbal Tea'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove Herbal Tea'));
    await tester.pump();
    expect(find.text('Herbal Tea'), findsNothing);
  });

  testWidgets(
    'subcategory chips scroll horizontally and edit with the entry dialog',
    (tester) async {
      await _openEditCategoryDialog(
        tester,
        subcategories: [
          'Herbal Tea',
          'Coffee',
          'Smoothies',
          'Cold Drinks',
          'Juices',
          'Milkshakes',
          'Sparkling Water',
        ],
      );

      final categoryDialog = find.byType(Dialog).first;
      final horizontalList = find.descendant(
        of: categoryDialog,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is SingleChildScrollView &&
              widget.scrollDirection == Axis.horizontal,
        ),
      );
      expect(horizontalList, findsOneWidget);
      final scrollable = tester.state<ScrollableState>(
        find.descendant(of: horizontalList, matching: find.byType(Scrollable)),
      );
      expect(scrollable.position.axis, Axis.horizontal);
      expect(scrollable.position.maxScrollExtent, greaterThan(0));

      await tester.drag(horizontalList, const Offset(-180, 0));
      await tester.pumpAndSettle();
      expect(scrollable.position.pixels, greaterThan(0));

      final beforeWheel = scrollable.position.pixels;
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: tester.getCenter(horizontalList),
          scrollDelta: const Offset(0, 120),
        ),
      );
      await tester.pumpAndSettle();
      expect(scrollable.position.pixels, greaterThan(beforeWheel));

      scrollable.position.jumpTo(0);
      await tester.pumpAndSettle();

      await tester
          .tapAt(tester.getRect(find.byTooltip('Edit Herbal Tea')).center);
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNWidgets(2));
      expect(find.text('Edit Subcategory'), findsOneWidget);
      expect(find.text('Subcategory Name *'), findsOneWidget);
      final subcategoryDialog = find.ancestor(
        of: find.text('Edit Subcategory'),
        matching: find.byType(Dialog),
      );
      final doneButton = find.descendant(
        of: subcategoryDialog,
        matching: find.widgetWithText(ElevatedButton, 'Done'),
      );

      final editNameField = find.byType(TextFormField).last;
      await tester.enterText(editNameField, 'Coffee');
      await tester.pump();
      expect(find.text('This subcategory already exists.'), findsOneWidget);
      expect(
        tester.widget<ElevatedButton>(doneButton).onPressed,
        isNull,
      );

      await tester.enterText(editNameField, 'Green Tea');
      await tester.pump();
      await tester.tap(doneButton);
      await tester.pumpAndSettle();
      expect(find.text('Herbal Tea'), findsNothing);
      expect(find.text('Green Tea'), findsOneWidget);
    },
  );
}
