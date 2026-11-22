import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/core/theme/app_colors.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/core/utils/responsive_size.dart';
import 'package:rdx_admin/widgets/reusable_widgets/empty_state.dart';
import 'package:rdx_admin/widgets/reusable_widgets/loading_indicator.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_header.dart';

final supportRequestDetailProvider =
    StreamProvider.family<Map<String, dynamic>?, String>((ref, requestId) {
  if (requestId.trim().isEmpty) {
    return Stream<Map<String, dynamic>?>.value(null);
  }
  return FirebaseFirestore.instance
      .collection('support_requests')
      .doc(requestId)
      .snapshots()
      .map((snapshot) => snapshot.exists ? snapshot.data() : null);
});

class SupportRequestDetailsScreen extends ConsumerWidget {
  const SupportRequestDetailsScreen({
    required this.requestId,
    super.key,
  });

  final String requestId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final request = ref.watch(supportRequestDetailProvider(requestId));

    return Scaffold(
      backgroundColor: colors.background,
      body: Column(
        children: [
          const RdxHeader(
            title: 'Support request',
            showBackButton: true,
          ),
          Expanded(
            child: request.when(
              loading: () => const LoadingIndicator(),
              error: (error, _) => EmptyState(
                message: 'Failed to load support request.\n$error',
              ),
              data: (data) {
                if (data == null) {
                  return const EmptyState(
                      message: 'Support request not found.');
                }
                return _SupportRequestBody(
                  requestId: requestId,
                  request: data,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SupportRequestBody extends StatelessWidget {
  const _SupportRequestBody({
    required this.requestId,
    required this.request,
  });

  final String requestId;
  final Map<String, dynamic> request;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final subject = request['subject']?.toString().trim() ?? '';
    final message = request['message']?.toString().trim() ?? '';
    final category = request['category']?.toString().trim() ?? '';
    final status = request['status']?.toString().trim() ?? '';
    final userId = request['user_id']?.toString().trim() ?? '';

    return SingleChildScrollView(
      padding: Responsive.pagePadding(context),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(context.h(20)),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(context.h(14)),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              subject.isEmpty ? 'Support request' : subject,
              style:
                  AppTextStyles.h2(context).copyWith(color: colors.textPrimary),
            ),
            SizedBox(height: context.h(16)),
            _RequestValue(label: 'Request ID', value: requestId),
            if (category.isNotEmpty)
              _RequestValue(label: 'Category', value: category),
            if (status.isNotEmpty)
              _RequestValue(label: 'Status', value: status),
            if (userId.isNotEmpty)
              _RequestValue(label: 'Customer ID', value: userId),
            _RequestValue(
              label: 'Received',
              value: _formatDateTime(request['created_at']),
            ),
            SizedBox(height: context.h(18)),
            Text(
              'Message',
              style: AppTextStyles.bodyLargeSemi(context)
                  .copyWith(color: colors.textPrimary),
            ),
            SizedBox(height: context.h(8)),
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(context.h(14)),
              decoration: BoxDecoration(
                color: colors.surfaceVariant,
                borderRadius: BorderRadius.circular(context.h(10)),
                border: Border.all(color: colors.border),
              ),
              child: Text(
                message.isEmpty ? 'No message provided.' : message,
                style: AppTextStyles.body(context)
                    .copyWith(color: colors.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDateTime(dynamic value) {
    final date = value is Timestamp
        ? value.toDate()
        : value is DateTime
            ? value
            : DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return 'Unavailable';

    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year} '
        '$hour:$minute $period';
  }
}

class _RequestValue extends StatelessWidget {
  const _RequestValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: context.h(10)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: context.w(105),
            child: Text(
              label,
              style:
                  AppTextStyles.body(context).copyWith(color: colors.textMuted),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: AppTextStyles.bodySemi(context)
                  .copyWith(color: colors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
