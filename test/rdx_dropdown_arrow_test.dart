import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_dropdown.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_multi_select_dropdown.dart';

void main() {
  testWidgets('clear option resets the value and closes the dropdown',
      (tester) async {
    String? selected = 'one';
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: RdxDropdown<String>(
              items: const ['one', 'two'],
              value: selected,
              labelBuilder: (value) => value,
              onChanged: (value) => setState(() => selected = value),
              searchable: true,
              clearOptionLabel: 'None',
              hint: 'Select an option',
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
    await tester.pumpAndSettle();
    expect(find.text('None'), findsOneWidget);

    await tester.tap(find.text('None'));
    await tester.pumpAndSettle();

    expect(selected, isNull);
    expect(find.text('Select an option'), findsOneWidget);
    expect(find.text('None'), findsNothing);
    expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsOneWidget);
  });

  testWidgets('None list item clears without becoming the selected value',
      (tester) async {
    const noneValue = '__none__';
    String? selected = 'one';
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: RdxDropdown<String>(
              items: const [noneValue, 'one', 'two'],
              value: selected,
              labelBuilder: (value) => value == noneValue ? 'None' : value,
              onChanged: (value) => setState(
                () => selected = value == noneValue ? null : value,
              ),
              hint: 'Select an option',
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
    await tester.pumpAndSettle();
    expect(find.text('None'), findsOneWidget);
    await tester.tap(find.text('None'));
    await tester.pumpAndSettle();

    expect(selected, isNull);
    expect(find.text('Select an option'), findsOneWidget);
    expect(find.text('None'), findsNothing);
    expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsOneWidget);
  });

  testWidgets('searchable dropdown arrow switches up and down immediately',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RdxDropdown<String>(
            items: const ['one', 'two'],
            value: 'one',
            labelBuilder: (value) => value,
            onChanged: (_) {},
            searchable: true,
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
    await tester.pump();
    expect(find.byIcon(Icons.keyboard_arrow_up_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.keyboard_arrow_up_rounded));
    await tester.pump();
    expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('searchable multi-select arrow switches up and down immediately',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RdxMultiDropdown<String>(
            items: const ['one', 'two'],
            value: const ['one'],
            labelBuilder: (value) => value,
            onChanged: (_) {},
            searchable: true,
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
    await tester.pump();
    expect(find.byIcon(Icons.keyboard_arrow_up_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.keyboard_arrow_up_rounded));
    await tester.pump();
    expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'multi-select All and None list options update and close the menu',
      (tester) async {
    var selected = <String>[];
    const noneValue = '__none__';
    const allValue = '__all__';
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: RdxMultiDropdown<String>(
              items: const [noneValue, allValue, 'one', 'two'],
              value: selected,
              labelBuilder: (value) {
                if (value == noneValue) return 'None';
                if (value == allValue) return 'All';
                return value;
              },
              onChanged: (values) => setState(() => selected = values),
              hint: 'Select items',
              allOptionValue: allValue,
              clearOptionValue: noneValue,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Select items'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
    await tester.pumpAndSettle();
    expect(find.text('None'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();

    expect(selected, [allValue]);
    expect(find.text('All'), findsOneWidget);
    expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('None'));
    await tester.pumpAndSettle();

    expect(selected, isEmpty);
    expect(find.text('Select items'), findsOneWidget);
    expect(find.text('None'), findsNothing);
    expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsOneWidget);
  });
}
