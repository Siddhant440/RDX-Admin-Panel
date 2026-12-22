import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_dropdown.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_search_bar.dart';

void main() {
  testWidgets('search bar matches responsive dropdown height and centers text',
      (tester) async {
    final heights = <double>[];
    final hintFontSizes = <double>[];

    for (final size in [const Size(360, 640), const Size(1200, 900)]) {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: size),
            child: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 320,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const RdxSearchBar(hintText: 'Search items'),
                      RdxDropdown<String>(
                        items: const ['Today'],
                        labelBuilder: (value) => value,
                        onChanged: (_) {},
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final searchHeight = tester.getSize(find.byType(RdxSearchBar)).height;
      final dropdownHeight =
          tester.getSize(find.byType(RdxDropdown<String>)).height;
      expect(searchHeight, closeTo(dropdownHeight, 0.01));
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.textAlignVertical, TextAlignVertical.center);
      hintFontSizes.add(field.decoration!.hintStyle!.fontSize!);
      heights.add(searchHeight);
    }

    expect(heights[0], lessThan(heights[1]));
    expect(hintFontSizes[0], lessThan(hintFontSizes[1]));
  });

  testWidgets('submit-only search runs on search action and clear resets it',
      (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final submitted = <String>[];
    var clearCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RdxSearchBar(
            controller: controller,
            hintText: 'Search items',
            submitOnSearch: true,
            onSubmitted: submitted.add,
            onClear: () {
              clearCount++;
              submitted.add('');
            },
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.search_rounded), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'pizza');
    await tester.pump();
    expect(submitted, isEmpty);

    await tester.tap(find.byTooltip('Search'));
    await tester.pump();
    expect(submitted, ['pizza']);
    expect(find.byTooltip('Clear search'), findsOneWidget);

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pump();
    expect(controller.text, isEmpty);
    expect(clearCount, 1);
    expect(submitted, ['pizza', '']);

    await tester.enterText(find.byType(TextField), 'burger');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    expect(submitted, ['pizza', '', 'burger']);
  });
}
