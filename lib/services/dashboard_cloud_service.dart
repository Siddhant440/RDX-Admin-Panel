import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import '../models/dashboard_stats_model.dart';

abstract class DashboardStatsService {
  Future<DashboardStatsModel> fetchStats({
    required String period,
    DateTime? startDate,
    DateTime? endDate,
  });
}

/// Fetches dashboard aggregations from the `getDashboardStats` Cloud Function.
///
/// The app must not recompute sales / funnel / mealtime / trends from raw
/// orders — all of that logic lives server-side.
class DashboardCloudService implements DashboardStatsService {
  DashboardCloudService({FirebaseFunctions? functions})
      : _functions =
            functions ?? FirebaseFunctions.instanceFor(region: 'us-central1');

  final FirebaseFunctions _functions;

  void _log(String message) {
    if (kDebugMode) debugPrint('[DashboardCloudService] $message');
  }

  /// [period] is one of: `today`, `yesterday`, `last_7_days`,
  /// `last_30_days`, `last_90_days`, or `custom`.
  /// Custom bounds are inclusive calendar dates in the restaurant's IST zone.
  @override
  Future<DashboardStatsModel> fetchStats({
    required String period,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final normalized = startDate == null ? _normalizePeriod(period) : 'custom';
    if (normalized == 'custom' && startDate == null) {
      throw ArgumentError('A start date is required for a custom range.');
    }
    final request = <String, dynamic>{'period': normalized};
    if (startDate != null) {
      request['start_date'] = _dateParameter(startDate);
      request['end_date'] = _dateParameter(endDate ?? startDate);
    }
    _log(
      'getDashboardStats request started '
      '(period: $normalized${startDate == null ? '' : ', '
          'start: ${request['start_date']}, end: ${request['end_date']}'}).',
    );

    try {
      final result = await _functions
          .httpsCallable('getDashboardStats')
          .call<Map<dynamic, dynamic>>(request);

      _log(
        'getDashboardStats response received '
        '(period: $normalized, data type: ${result.data.runtimeType}).',
      );
      final data = Map<String, dynamic>.from(result.data as Map? ?? {});
      _log('Parsing dashboard response fields: ${data.keys.join(', ')}.');
      final stats = dashboardStatsFromCloud(data);
      _log(
        'Dashboard response parsed successfully '
        '(period label: ${stats.periodLabel}, '
        'attention items: ${stats.attentionItems.length}, '
        'top-selling items: ${stats.topSellingItems.length}).',
      );
      return stats;
    } on FirebaseFunctionsException catch (e) {
      _log('getDashboardStats failed (Functions code: ${e.code}).');
      rethrow;
    } catch (error) {
      _log(
          'getDashboardStats response processing failed (${error.runtimeType}).');
      rethrow;
    }
  }

  static String _normalizePeriod(String period) {
    final p = period.trim().toLowerCase();
    if (p == 'custom') return 'custom';
    if (p == 'yesterday') return 'yesterday';
    if (p == 'last_30_days' || p == 'last 30 days') return 'last_30_days';
    if (p == 'last_90_days' || p == 'last 90 days') return 'last_90_days';
    if (p == 'last_7_days' || p == 'last 7 days') return 'last_7_days';
    return 'today';
  }

  static String _dateParameter(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
