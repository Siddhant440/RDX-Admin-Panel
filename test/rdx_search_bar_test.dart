import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_search_bar.dart';

void main() {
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
