import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/models/dashboard_stats_model.dart';
import 'package:rdx_admin/screens/dashboard/widgets/dashboard_attention_panel.dart';
import 'package:rdx_admin/screens/dashboard/widgets/dashboard_funnel.dart';

void main() {
  testWidgets('needs attention displays actionable item cards', (tester) async {
    var tapped = false;
    const item = AttentionItem(
      kind: AttentionKind.pendingPayment,
      severity: AttentionSeverity.warning,
      title: 'Pending payment',
      subtitle: 'Order #123 needs payment',
      route: '/live-orders',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DashboardAttentionPanel(
            items: const [item],
            onItemTap: (_) => tapped = true,
          ),
        ),
      ),
    );

    expect(find.text('Pending payment'), findsOneWidget);
    expect(find.text('Order #123 needs payment'), findsOneWidget);
    expect(find.text('Warning'), findsOneWidget);
    expect(
      find.ancestor(
        of: find.text('Pending payment'),
        matching: find.byType(InkWell),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Pending payment'));
    expect(tapped, isTrue);
  });

  testWidgets('empty order funnel keeps its heading without subtitle',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: DashboardFunnel(stats: DashboardStatsModel()),
          ),
        ),
      ),
    );

    expect(find.text('Order funnel'), findsOneWidget);
    expect(
        find.textContaining('total orders during this period'), findsNothing);
    expect(find.text('No order data available'), findsOneWidget);
  });
}
