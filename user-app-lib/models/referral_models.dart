import 'package:cloud_firestore/cloud_firestore.dart';

class ReferralBenefits {
  final int referrerPoints;
  final int referredPoints;
  final String description;

  const ReferralBenefits({
    required this.referrerPoints,
    required this.referredPoints,
    required this.description,
  });

  factory ReferralBenefits.fromJson(Map<String, dynamic>? json) {
    final data = json ?? const <String, dynamic>{};
    return ReferralBenefits(
      referrerPoints: _readInt(data['referrer_points']),
      referredPoints: _readInt(data['referred_points']),
      description: data['description']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'referrer_points': referrerPoints,
        'referred_points': referredPoints,
        'description': description,
      };
}

class AppliedReferral {
  final String status;
  final String? code;
  final DateTime? createdAt;
  final DateTime? qualifiedAt;
  final DateTime? rewardedAt;
  final int rewardPoints;

  const AppliedReferral({
    required this.status,
    required this.code,
    required this.createdAt,
    required this.qualifiedAt,
    required this.rewardedAt,
    required this.rewardPoints,
  });

  factory AppliedReferral.fromJson(Map<String, dynamic> json) {
    return AppliedReferral(
      status: json['status']?.toString() ?? 'pending',
      code: _readString(json['code']),
      createdAt: _readDateTime(json['created_at']),
      qualifiedAt: _readDateTime(json['qualified_at']),
      rewardedAt: _readDateTime(json['rewarded_at']),
      rewardPoints: _readInt(json['reward_points']),
    );
  }

  Map<String, dynamic> toJson() => {
        'status': status,
        'code': code,
        'created_at': createdAt?.toIso8601String(),
        'qualified_at': qualifiedAt?.toIso8601String(),
        'rewarded_at': rewardedAt?.toIso8601String(),
        'reward_points': rewardPoints,
      };
}

class ReferralHistoryEntry {
  final String label;
  final String status;
  final String rewardStatus;
  final int rewardPoints;
  final DateTime? createdAt;
  final DateTime? qualifiedAt;
  final DateTime? rewardedAt;

  const ReferralHistoryEntry({
    required this.label,
    required this.status,
    required this.rewardStatus,
    required this.rewardPoints,
    required this.createdAt,
    required this.qualifiedAt,
    required this.rewardedAt,
  });

  factory ReferralHistoryEntry.fromJson(Map<String, dynamic> json) {
    return ReferralHistoryEntry(
      label: json['referred_label']?.toString() ?? 'Referred customer',
      status: json['status']?.toString() ?? 'pending',
      rewardStatus: json['reward_status']?.toString() ?? 'pending',
      rewardPoints: _readInt(json['reward_points']),
      createdAt: _readDateTime(json['created_at']),
      qualifiedAt: _readDateTime(json['qualified_at']),
      rewardedAt: _readDateTime(json['rewarded_at']),
    );
  }

  Map<String, dynamic> toJson() => {
        'referred_label': label,
        'status': status,
        'reward_status': rewardStatus,
        'reward_points': rewardPoints,
        'created_at': createdAt?.toIso8601String(),
        'qualified_at': qualifiedAt?.toIso8601String(),
        'rewarded_at': rewardedAt?.toIso8601String(),
      };
}

class ReferralOverview {
  final bool enabled;
  final String? referralCode;
  final ReferralBenefits benefits;
  final String? appLink;
  final bool canApply;
  final bool opportunityOpen;
  final String? eligibilityReason;
  final AppliedReferral? appliedReferral;
  final List<ReferralHistoryEntry> history;
  final String? nextCursor;

  const ReferralOverview({
    required this.enabled,
    required this.referralCode,
    required this.benefits,
    required this.appLink,
    required this.canApply,
    required this.opportunityOpen,
    required this.eligibilityReason,
    required this.appliedReferral,
    required this.history,
    required this.nextCursor,
  });

  factory ReferralOverview.fromJson(Map<String, dynamic> json) {
    final benefits = json['benefits'];
    final appliedReferral = json['applied_referral'];
    final history = json['history'];
    return ReferralOverview(
      enabled: json['enabled'] == true,
      referralCode: _readString(json['referral_code']),
      benefits: ReferralBenefits.fromJson(
        benefits is Map ? Map<String, dynamic>.from(benefits) : null,
      ),
      appLink: _readString(json['app_link']),
      canApply: json['can_apply'] == true,
      opportunityOpen: json['opportunity_open'] == true,
      eligibilityReason: _readString(json['eligibility_reason']),
      appliedReferral: appliedReferral is Map
          ? AppliedReferral.fromJson(Map<String, dynamic>.from(appliedReferral))
          : null,
      history: history is List
          ? history
              .whereType<Map>()
              .map((item) => ReferralHistoryEntry.fromJson(
                    Map<String, dynamic>.from(item),
                  ))
              .toList()
          : const [],
      nextCursor: _readString(json['next_cursor']),
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'referral_code': referralCode,
        'benefits': benefits.toJson(),
        'app_link': appLink,
        'can_apply': canApply,
        'opportunity_open': opportunityOpen,
        'eligibility_reason': eligibilityReason,
        'applied_referral': appliedReferral?.toJson(),
        'history': history.map((entry) => entry.toJson()).toList(),
        'next_cursor': nextCursor,
      };

  ReferralOverview append(ReferralOverview next) {
    return ReferralOverview(
      enabled: next.enabled,
      referralCode: next.referralCode,
      benefits: next.benefits,
      appLink: next.appLink,
      canApply: next.canApply,
      opportunityOpen: next.opportunityOpen,
      eligibilityReason: next.eligibilityReason,
      appliedReferral: next.appliedReferral,
      history: [...history, ...next.history],
      nextCursor: next.nextCursor,
    );
  }
}

class ReferralApplyResult {
  final bool alreadyApplied;
  final String status;

  const ReferralApplyResult({
    required this.alreadyApplied,
    required this.status,
  });

  factory ReferralApplyResult.fromJson(Map<String, dynamic> json) {
    return ReferralApplyResult(
      alreadyApplied: json['already_applied'] == true,
      status: json['status']?.toString() ?? 'pending',
    );
  }
}

int _readInt(Object? value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

String? _readString(Object? value) {
  final string = value?.toString().trim();
  return string == null || string.isEmpty ? null : string;
}

DateTime? _readDateTime(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}
