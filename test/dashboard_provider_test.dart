import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/models/dashboard_stats_model.dart';
import 'package:rdx_admin/providers/dashboard_provider.dart';
import 'package:rdx_admin/screens/dashboard/dashboard_screen.dart';
import 'package:rdx_admin/services/dashboard_cloud_service.dart';

void main() {
  testWidgets('dashboard end date picker is disabled until start is selected',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _FakeDashboardStatsService();
    final provider = DashboardProvider(service: service);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [dashboardProvider.overrideWith((ref) => provider)],
        child: const MaterialApp(home: DashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Last 30 days'), findsOneWidget);
    expect(find.text('Last 90 days'), findsOneWidget);
    final dateRangeButton = find.byKey(
      const ValueKey('dashboard-date-range-button'),
    );
    expect(dateRangeButton, findsOneWidget);
    await tester.tap(dateRangeButton);
    await tester.pumpAndSettle();

    final startField = find.byKey(
      const ValueKey('dashboard-start-date-picker'),
    );
    final endField = find.byKey(
      const ValueKey('dashboard-end-date-picker'),
    );
    expect(tester.widget<InkWell>(endField).onTap, isNull);

    await tester.tap(startField);
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);

    final today =
        DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    final todayLabel = '${DateTime(today.year, today.month, today.day).day}';
    await tester.tap(
      find
          .descendant(
            of: find.byType(DatePickerDialog),
            matching: find.text(todayLabel),
          )
          .last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(provider.selectedStartDate, isNotNull);
    expect(provider.selectedEndDate, isNull);
    expect(tester.getSize(dateRangeButton).width, greaterThan(300));
    expect(find.text('Select date range'), findsOneWidget);
    expect(tester.widget<InkWell>(endField).onTap, isNotNull);

    await tester.tap(endField);
    await tester.pumpAndSettle();
    final endPicker = find.byType(DatePickerDialog);
    await tester.tap(
      find
          .descendant(
            of: find.byType(CalendarDatePicker),
            matching: find.text(todayLabel),
          )
          .last,
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: endPicker, matching: find.text('OK')),
    );
    await tester.pumpAndSettle();

    final rangeText = tester.widget<Text>(
      find.descendant(of: dateRangeButton, matching: find.byType(Text)),
    );
    expect(rangeText.data, contains(' - '));
    expect(provider.selectedEndDate, isNotNull);
    expect(find.text('Select date range'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  test('custom dashboard range sends one-day then inclusive date bounds',
      () async {
    final service = _FakeDashboardStatsService();
    final provider = DashboardProvider(service: service);
    final today =
        DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    final startDate = DateTime(today.year, today.month, today.day)
        .subtract(const Duration(days: 3));
    final endDate = startDate.add(const Duration(days: 2));

    await provider.setStartDate(startDate);
    expect(service.requests.single.period, 'custom');
    expect(service.requests.single.startDate, startDate);
    expect(service.requests.single.endDate, isNull);

    await provider.setEndDate(endDate);
    expect(service.requests.last.period, 'custom');
    expect(service.requests.last.startDate, startDate);
    expect(service.requests.last.endDate, endDate);

    await provider.clearEndDate();
    expect(provider.selectedEndDate, isNull);
    expect(service.requests.last.endDate, isNull);
  });

  test('dashboard date range rejects an end date before its start', () async {
    final service = _FakeDashboardStatsService();
    final provider = DashboardProvider(service: service);
    final today =
        DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    final startDate = DateTime(today.year, today.month, today.day)
        .subtract(const Duration(days: 1));

    await provider.setStartDate(startDate);
    await expectLater(
      provider.setEndDate(startDate.subtract(const Duration(days: 1))),
      throwsArgumentError,
    );
    expect(service.requests, hasLength(1));
  });

  test('dashboard date range cannot choose an end date first', () {
    final provider = DashboardProvider(service: _FakeDashboardStatsService());

    expect(
      () => provider.setEndDate(DateTime(2026, 11, 30)),
      throwsStateError,
    );
  });

  test('dashboard start date cannot be set in the future', () async {
    final service = _FakeDashboardStatsService();
    final provider = DashboardProvider(service: service);
    final today =
        DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    final tomorrow = DateTime(today.year, today.month, today.day)
        .add(const Duration(days: 1));

    await expectLater(provider.setStartDate(tomorrow), throwsArgumentError);
    expect(service.requests, isEmpty);
  });

  test('selecting a preset period clears a custom date range', () async {
    final service = _FakeDashboardStatsService();
    final provider = DashboardProvider(service: service);
    final today =
        DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));

    await provider.setStartDate(DateTime(today.year, today.month, today.day));
    await provider.setPeriod('Last 7 days');

    expect(provider.selectedStartDate, isNull);
    expect(provider.selectedEndDate, isNull);
    expect(service.requests.last.period, 'last_7_days');
  });

  test('last 30 and 90 day presets request their matching periods', () async {
    final service = _FakeDashboardStatsService();
    final provider = DashboardProvider(service: service);

    await provider.setPeriod('Last 30 days');
    expect(service.requests.last.period, 'last_30_days');

    await provider.setPeriod('Last 90 days');
    expect(service.requests.last.period, 'last_90_days');
  });
}

class _FakeDashboardStatsService implements DashboardStatsService {
  final List<_FetchRequest> requests = [];

  @override
  Future<DashboardStatsModel> fetchStats({
    required String period,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    requests.add(_FetchRequest(period, startDate, endDate));
    return const DashboardStatsModel();
  }
}

class _FetchRequest {
  const _FetchRequest(this.period, this.startDate, this.endDate);

  final String period;
  final DateTime? startDate;
  final DateTime? endDate;
}
