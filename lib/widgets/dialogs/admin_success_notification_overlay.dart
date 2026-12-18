import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/core/theme/app_colors.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/core/utils/responsive_size.dart';
import 'package:rdx_admin/providers/auth_provider.dart';
import 'package:rdx_admin/providers/notification_provider.dart';
import 'package:rdx_admin/services/admin_success_notification_service.dart';

class AdminSuccessNotificationOverlay extends ConsumerStatefulWidget {
  const AdminSuccessNotificationOverlay({
    required this.bottomInset,
    super.key,
  });

  final double bottomInset;

  @override
  ConsumerState<AdminSuccessNotificationOverlay> createState() =>
      _AdminSuccessNotificationOverlayState();
}

class _AdminSuccessNotificationOverlayState
    extends ConsumerState<AdminSuccessNotificationOverlay> {
  Timer? _dismissTimer;

  @override
  void initState() {
    super.initState();
    AdminSuccessNotificationService.current.addListener(_onNoticeChanged);
    _onNoticeChanged();
  }

  @override
  void dispose() {
    AdminSuccessNotificationService.current.removeListener(_onNoticeChanged);
    _dismissTimer?.cancel();
    AdminSuccessNotificationService.clear();
    super.dispose();
  }

  void _onNoticeChanged() {
    _dismissTimer?.cancel();
    final notice = AdminSuccessNotificationService.current.value;
    if (notice == null) return;

    _dismissTimer = Timer(
      const Duration(seconds: 4),
      () => AdminSuccessNotificationService.dismiss(notice.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canViewNotifications = ref.watch(authProvider
        .select((provider) => provider.permissions.canViewNotifications));
    var hasIncomingToast = false;
    if (canViewNotifications) {
      final incomingActivity = ref.watch(
        notificationProvider.select((provider) => provider.incomingActivity),
      );
      hasIncomingToast = incomingActivity.any(
        (notification) => !(notification.category == 'order' &&
            notification.title.trim().toLowerCase() == 'new app order' &&
            notification.sourceId?.trim().isNotEmpty == true),
      );
    }
    final width = (MediaQuery.sizeOf(context).width - context.w(32))
        .clamp(0.0, context.w(390))
        .toDouble();

    return ValueListenableBuilder<AdminSuccessNotification?>(
      valueListenable: AdminSuccessNotificationService.current,
      builder: (context, notice, _) {
        if (notice == null) return const SizedBox.shrink();

        return Positioned(
          right: context.w(16),
          bottom: widget.bottomInset + (hasIncomingToast ? context.h(154) : 0),
          child: SizedBox(
            width: width,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (child, animation) => SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.12),
                  end: Offset.zero,
                ).animate(animation),
                child: FadeTransition(opacity: animation, child: child),
              ),
              child: _SuccessToast(
                key: ValueKey(notice.id),
                message: notice.message,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SuccessToast extends StatelessWidget {
  const _SuccessToast({
    required this.message,
    super.key,
  });

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final radius = BorderRadius.circular(context.h(16));

    return Material(
      color: Colors.transparent,
      elevation: 16,
      shadowColor: const Color(0xFF2C83B8).withValues(alpha: 0.2),
      borderRadius: radius,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          context.w(14),
          context.h(13),
          context.w(8),
          context.h(13),
        ),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFD9F0FF),
              Color(0xFFFFFFFF),
              Color(0xFFEAF7FF),
            ],
          ),
          borderRadius: radius,
          border: Border.all(color: const Color(0xFFB7DDF3)),
        ),
        child: Row(
          children: [
            Container(
              width: context.h(38),
              height: context.h(38),
              decoration: BoxDecoration(
                color: const Color(0xFF2C83B8).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.check_rounded,
                color: const Color(0xFF2677A8),
                size: context.h(22),
              ),
            ),
            SizedBox(width: context.w(11)),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Success',
                    style: AppTextStyles.bodyLargeSemi(context).copyWith(
                      color: const Color(0xFF1F5E83),
                    ),
                  ),
                  SizedBox(height: context.h(2)),
                  Text(
                    message,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.body(context).copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () {
                final notice = AdminSuccessNotificationService.current.value;
                if (notice != null) {
                  AdminSuccessNotificationService.dismiss(notice.id);
                }
              },
              icon: Icon(
                Icons.close_rounded,
                size: context.h(17),
                color: const Color(0xFF56829B),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
