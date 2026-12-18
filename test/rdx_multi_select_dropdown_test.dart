import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_multi_select_dropdown.dart';

class _DropdownHarness extends StatefulWidget {
  const _DropdownHarness();

  @override
  State<_DropdownHarness> createState() => _DropdownHarnessState();
}

class _DropdownHarnessState extends State<_DropdownHarness> {
  List<String> _selected = ['bravo', 'charlie'];

  static const _labels = {
    'none': 'None',
    'all': 'All',
    'alpha': 'Alpha',
    'bravo': 'Bravo',
    'charlie': 'Charlie',
    'delta': 'Delta',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: RdxMultiDropdown<String>(
          key: const ValueKey('applicability-dropdown'),
          label: 'Applicability',
          items: const ['none', 'all', 'alpha', 'bravo', 'charlie', 'delta'],
          value: _selected,
          labelBuilder: (value) => _labels[value]!,
          allOptionValue: 'all',
          clearOptionValue: 'none',
          selectedOptionsFirst: true,
          onChanged: (values) => setState(() => _selected = values),
        ),
      ),
    );
  }
}

void main() {
  testWidgets(
    'selected options stay at the top until the dropdown is reopened',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: _DropdownHarness()),
      );

      final trigger = find.byKey(const ValueKey('applicability-dropdown'));
      await tester.tap(trigger);
      await tester.pumpAndSettle();

      expect(tester.getTopLeft(find.text('All')).dy,
          lessThan(tester.getTopLeft(find.text('Bravo')).dy));
      expect(tester.getTopLeft(find.text('Bravo')).dy,
          lessThan(tester.getTopLeft(find.text('Alpha')).dy));
      await tester.tap(find.text('Delta'));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('Delta')).dy,
          lessThan(tester.getTopLeft(find.text('Alpha')).dy));
      await tester.tap(find.text('Bravo'));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('Bravo')).dy,
          lessThan(tester.getTopLeft(find.text('Alpha')).dy));

      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      await tester.tap(trigger);
      await tester.pumpAndSettle();

      expect(tester.getTopLeft(find.text('Charlie')).dy,
          lessThan(tester.getTopLeft(find.text('Alpha')).dy));
      expect(tester.getTopLeft(find.text('Alpha')).dy,
          lessThan(tester.getTopLeft(find.text('Bravo')).dy));
    },
  );
}
