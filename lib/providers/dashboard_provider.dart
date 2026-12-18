import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/dashboard_stats_model.dart';
import '../services/dashboard_cloud_service.dart';

/// All dashboard numbers come from [DashboardCloudService] / `getDashboardStats`.
/// The app does not aggregate orders, inventory, or coupons locally.
class DashboardProvider extends ChangeNotifier {
  DashboardProvider({DashboardStatsService? service})
      : _service = service ?? DashboardCloudService();

  final DashboardStatsService _service;

  bool isLoading = false;
  String? errorMessage;
  DashboardStatsModel? stats;

  void _log(String message) {
    if (kDebugMode) debugPrint('[DashboardProvider] $message');
  }

  void _logFailure(String operation, Object error, StackTrace stackTrace) {
    _log('$operation failed (${error.runtimeType}): $error\n$stackTrace');
  }

  /// Today | Yesterday | Last 7 days | Last 30 days | Last 90 days
  String selectedPeriod = 'Today';
  DateTime? selectedStartDate;
  DateTime? selectedEndDate;
  int _loadGeneration = 0;

  bool get hasCustomDateRange => selectedStartDate != null;

  String get _periodKey {
    switch (selectedPeriod) {
      case 'Yesterday':
        return 'yesterday';
      case 'Last 7 days':
        return 'last_7_days';
      case 'Last 30 days':
        return 'last_30_days';
      case 'Last 90 days':
        return 'last_90_days';
      case 'Custom':
        return 'custom';
      default:
        return 'today';
    }
  }

  Future<void> load() async {
    final requestGeneration = ++_loadGeneration;
    _log(
      'Dashboard load started '
      '(period: $selectedPeriod, key: $_periodKey, '
      'date range: $_selectedRangeLabel, '
      'existing stats: ${stats != null}).',
    );
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final next = await _fetchStats();
      if (requestGeneration != _loadGeneration) return;
      stats = next;
      errorMessage = null;
      _log(
        'Dashboard load completed '
        '(period: $selectedPeriod, stats available: ${stats != null}).',
      );
    } catch (error, stackTrace) {
      if (requestGeneration != _loadGeneration) return;
      _logFailure('Dashboard load', error, stackTrace);
      errorMessage = 'Failed to load dashboard.';
    } finally {
      if (requestGeneration == _loadGeneration) {
        isLoading = false;
        notifyListeners();
        _log(
          'Dashboard loading state cleared '
          '(error: ${errorMessage != null}, stats available: ${stats != null}).',
        );
      }
    }
  }

  /// Re-fetch from cloud (e.g. pull-to-refresh or after settling an order).
  Future<void> refreshOperational() async {
    // Operational counts are included in getDashboardStats — full refresh.
    final requestGeneration = ++_loadGeneration;
    final wasLoading = isLoading;
    _log(
      'Operational dashboard refresh started '
      '(period: $_periodKey, date range: $_selectedRangeLabel).',
    );
    try {
      final next = await _fetchStats();
      if (requestGeneration != _loadGeneration) return;
      stats = next;
      errorMessage = null;
      if (wasLoading) isLoading = false;
      notifyListeners();
      _log('Operational dashboard refresh completed.');
    } catch (error, stackTrace) {
      if (requestGeneration != _loadGeneration) return;
      _logFailure('Operational dashboard refresh', error, stackTrace);
      // Keep existing stats on background refresh failure.
      errorMessage = 'Failed to refresh dashboard.';
      if (wasLoading) isLoading = false;
      notifyListeners();
    }
  }

  Future<void> setPeriod(String period) async {
    if (selectedPeriod == period && !hasCustomDateRange) {
      _log('Period change skipped; "$period" is already selected.');
      return;
    }
    _log('Dashboard period change requested: $selectedPeriod -> $period.');
    selectedPeriod = period;
    selectedStartDate = null;
    selectedEndDate = null;
    notifyListeners();
    await load();
  }

  Future<void> setStartDate(DateTime date) {
    final start = _dateOnly(date);
    final end = selectedEndDate;
    return setDateRange(
      startDate: start,
      endDate: end != null && !end.isBefore(start) ? end : null,
    );
  }

  Future<void> setEndDate(DateTime date) {
    final start = selectedStartDate;
    if (start == null) {
      throw StateError('Choose a start date before an end date.');
    }
    return setDateRange(startDate: start, endDate: date);
  }

  Future<void> clearStartDate() => setPeriod('Today');

  Future<void> clearEndDate() {
    final start = selectedStartDate;
    if (start == null) return Future<void>.value();
    return setDateRange(startDate: start);
  }

  Future<void> setDateRange({
    required DateTime startDate,
    DateTime? endDate,
  }) async {
    final start = _dateOnly(startDate);
    final end = endDate == null ? null : _dateOnly(endDate);
    final today = _todayInRestaurantZone();

    if (start.isAfter(today)) {
      throw ArgumentError.value(startDate, 'startDate', 'Cannot be in future.');
    }
    if (end != null && end.isAfter(today)) {
      throw ArgumentError.value(endDate, 'endDate', 'Cannot be in future.');
    }
    if (end != null && end.isBefore(start)) {
      throw ArgumentError.value(
        endDate,
        'endDate',
        'Cannot be before startDate.',
      );
    }

    selectedPeriod = 'Custom';
    selectedStartDate = start;
    selectedEndDate = end;
    notifyListeners();
    await load();
  }

  String get _selectedRangeLabel {
    if (selectedStartDate == null) return 'none';
    final start = _dateParameter(selectedStartDate!);
    final end =
        selectedEndDate == null ? start : _dateParameter(selectedEndDate!);
    return '$start to $end';
  }

  Future<DashboardStatsModel> _fetchStats() {
    return _service.fetchStats(
      period: _periodKey,
      startDate: selectedStartDate,
      endDate: selectedEndDate,
    );
  }

  static DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  static DateTime _todayInRestaurantZone() {
    final now =
        DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    return DateTime(now.year, now.month, now.day);
  }

  static String _dateParameter(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

final dashboardCloudServiceProvider = Provider<DashboardCloudService>(
  (ref) => DashboardCloudService(),
);

final dashboardProvider = ChangeNotifierProvider<DashboardProvider>((ref) {
  return DashboardProvider(service: ref.watch(dashboardCloudServiceProvider));
});
