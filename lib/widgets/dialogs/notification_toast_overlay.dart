import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/core/errors/app_exception.dart';
import 'package:rdx_admin/core/errors/error_logger.dart';
import 'package:rdx_admin/core/errors/error_mapper.dart';
import 'package:rdx_admin/core/theme/app_colors.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/core/utils/responsive_size.dart';
import 'package:rdx_admin/models/notification_model.dart';
import 'package:rdx_admin/models/order_model.dart';
import 'package:rdx_admin/providers/auth_provider.dart';
import 'package:rdx_admin/providers/notification_provider.dart';
import 'package:rdx_admin/providers/order_providers.dart';
import 'package:rdx_admin/widgets/dialogs/notification_details_dialog.dart';
import 'package:rdx_admin/widgets/reusable_widgets/loading_indicator.dart';

class NotificationToastOverlay extends ConsumerWidget {
  const NotificationToastOverlay({
    required this.bottomInset,
    super.key,
  });

  final double bottomInset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (orderNotification, toastNotification) = ref.watch(
      notificationProvider.select((provider) {
        NotificationModel? orderNotification;
        NotificationModel? toastNotification;
        for (final notification in provider.incomingActivity) {
          final isOrderDecision = notification.category == 'order' &&
              notification.title.trim().toLowerCase() == 'new app order' &&
              notification.sourceId?.trim().isNotEmpty == true;
          if (isOrderDecision) {
            orderNotification ??= notification;
          } else {
            toastNotification ??= notification;
          }
        }
        return (orderNotification, toastNotification);
      }),
    );
    final width = (MediaQuery.sizeOf(context).width - context.w(32))
        .clamp(0.0, context.w(390))
        .toDouble();

    return Positioned.fill(
      child: Stack(
        children: [
          if (orderNotification != null) ...[
            const ModalBarrier(
              key: ValueKey('new-order-modal-barrier'),
              dismissible: false,
              color: Color(0x99000000),
              semanticsLabel: 'New order requires a decision',
            ),
            PopScope(
              canPop: false,
              child: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(context.w(16)),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: context.w(480)),
                      child: _IncomingNotificationToast(
                        key: ValueKey(orderNotification.id),
                        notification: orderNotification,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (toastNotification != null)
            Positioned(
              right: context.w(16),
              bottom: bottomInset,
              child: SizedBox(
                width: width,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  transitionBuilder: (child, animation) => SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.12),
                      end: Offset.zero,
                    ).animate(animation),
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: _IncomingNotificationToast(
                    key: ValueKey(toastNotification.id),
                    notification: toastNotification,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _IncomingNotificationToast extends ConsumerStatefulWidget {
  const _IncomingNotificationToast({
    required this.notification,
    super.key,
  });

  final NotificationModel notification;

  @override
  ConsumerState<_IncomingNotificationToast> createState() =>
      _IncomingNotificationToastState();
}

class _IncomingNotificationToastState
    extends ConsumerState<_IncomingNotificationToast> {
  Timer? _dismissTimer;
  Timer? _decisionCountdown;
  int _remainingSeconds = 0;
  bool _decisionExpired = false;
  bool _isProcessingOrder = false;
  bool? _processingAccept;
  String? _actionErrorMessage;
  bool _canContinueOffline = false;

  bool get _requiresOrderDecision =>
      widget.notification.category == 'order' &&
      widget.notification.title.trim().toLowerCase() == 'new app order' &&
      widget.notification.sourceId?.trim().isNotEmpty == true;

  @override
  void initState() {
    super.initState();
    if (_requiresOrderDecision) {
      _remainingSeconds = _secondsUntilDecisionDeadline();
      if (_remainingSeconds == 0) {
        WidgetsBinding.instance
            .addPostFrameCallback((_) => _expireOrderAlert());
      } else {
        _decisionCountdown = Timer.periodic(
          const Duration(seconds: 1),
          _onDecisionCountdownTick,
        );
      }
    } else {
      _startDismissTimer();
    }
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    _decisionCountdown?.cancel();
    super.dispose();
  }

  int _secondsUntilDecisionDeadline() {
    final milliseconds = widget.notification.orderDecisionDeadline
        .difference(DateTime.now())
        .inMilliseconds;
    if (milliseconds <= 0) return 0;
    return (milliseconds / Duration.millisecondsPerSecond).ceil();
  }

  void _onDecisionCountdownTick(Timer timer) {
    final remaining = _secondsUntilDecisionDeadline();
    if (remaining == 0) {
      timer.cancel();
      _decisionCountdown = null;
      _expireOrderAlert();
      return;
    }
    if (mounted) setState(() => _remainingSeconds = remaining);
  }

  void _expireOrderAlert() {
    if (_decisionExpired || !mounted || !_requiresOrderDecision) return;
    _decisionExpired = true;
    ref
        .read(notificationProvider)
        .resolveIncomingOrder(widget.notification.sourceId!);
  }

  String get _formattedDecisionTime {
    final minutes = _remainingSeconds ~/ 60;
    final seconds = _remainingSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  void _dismiss() {
    if (_requiresOrderDecision) return;
    if (!mounted) return;
    ref
        .read(notificationProvider)
        .dismissIncomingActivity(widget.notification.id);
  }

  void _startDismissTimer() {
    _dismissTimer?.cancel();
    if (_requiresOrderDecision) return;
    _dismissTimer = Timer(const Duration(seconds: 8), _dismiss);
  }

  Future<void> _openDetails() async {
    if (_requiresOrderDecision) return;
    final notification = widget.notification;
    final provider = ref.read(notificationProvider);
    final uid = ref.read(authProvider).user?.uid;
    if (uid != null) {
      await provider.markActivityRead(notification.id, uid);
    }
    if (!mounted) return;

    provider.dismissIncomingActivity(notification.id);
    await openNotificationDestination(context, notification);
  }

  Future<void> _decideAppOrder({required bool accept}) async {
    if (_isProcessingOrder || !_requiresOrderDecision) return;
    setState(() {
      _isProcessingOrder = true;
      _processingAccept = accept;
      _actionErrorMessage = null;
      _canContinueOffline = false;
    });

    try {
      await ref.read(orderServiceProvider).updateOrderStatus(
            orderId: widget.notification.sourceId!,
            newStatus: accept ? OrderStatus.preparing : OrderStatus.cancelled,
            reason: accept ? null : 'Rejected by restaurant',
          );
      if (!mounted) return;
      ref
          .read(notificationProvider)
          .resolveIncomingOrder(widget.notification.sourceId!);
    } catch (error, stackTrace) {
      ErrorLogger.log(
        error,
        stackTrace: stackTrace,
        context: 'Incoming app order action',
        operation: accept ? 'accept order' : 'reject order',
      );
      if (!mounted) return;
      final mappedError = ErrorMapper.map(error, stackTrace);
      setState(() {
        _actionErrorMessage = mappedError.message;
        _canContinueOffline =
            mappedError is NetworkException || mappedError is TimeoutException;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isProcessingOrder = false;
          _processingAccept = null;
        });
      }
    }
  }

  Widget _orderActionProgressIcon(BuildContext context) => SizedBox(
        width: context.h(16),
        height: context.h(16),
        child: LoadingIndicator(size: context.h(16)),
      );

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final notification = widget.notification;
    final order = _requiresOrderDecision
        ? ref.watch(
            notificationProvider.select(
              (state) => state.incomingOrders[notification.sourceId!],
            ),
          )
        : null;

    return MouseRegion(
      key: _requiresOrderDecision
          ? const ValueKey('new-order-decision-dialog')
          : null,
      onEnter: (_) => _dismissTimer?.cancel(),
      onExit: (_) => _startDismissTimer(),
      child: Material(
        color: colors.surface,
        elevation: 14,
        shadowColor: AppColors.black.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(context.h(16)),
        child: InkWell(
          onTap: _requiresOrderDecision ? null : _openDetails,
          borderRadius: BorderRadius.circular(context.h(16)),
          child: Container(
            padding: EdgeInsets.fromLTRB(
              context.w(15),
              context.h(13),
              context.w(10),
              context.h(13),
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(context.h(16)),
              border: Border.all(color: colors.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: context.h(38),
                      height: context.h(38),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(context.h(11)),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        notificationCategoryIcon(notification.category),
                        color: AppColors.primary,
                        size: context.h(20),
                      ),
                    ),
                    SizedBox(width: context.w(10)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'NEW ${notificationCategoryLabel(notification.category).toUpperCase()}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                AppTextStyles.bodySmallSemi(context).copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.55,
                            ),
                          ),
                          SizedBox(height: context.h(2)),
                          Text(
                            _relativeTime(notification.createdAt),
                            style: AppTextStyles.bodySmallSemi(context)
                                .copyWith(color: colors.textMuted),
                          ),
                        ],
                      ),
                    ),
                    if (!_requiresOrderDecision)
                      IconButton(
                        tooltip: 'Dismiss notification',
                        onPressed: _dismiss,
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.close,
                          size: context.h(17),
                          color: colors.textMuted,
                        ),
                      ),
                    if (_requiresOrderDecision)
                      Container(
                        key: const ValueKey('new-order-decision-timer'),
                        padding: EdgeInsets.symmetric(
                          horizontal: context.w(9),
                          vertical: context.h(5),
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.warning.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.timer_outlined,
                              size: context.h(15),
                              color: AppColors.warning,
                            ),
                            SizedBox(width: context.w(4)),
                            Text(
                              _formattedDecisionTime,
                              style:
                                  AppTextStyles.bodySmallSemi(context).copyWith(
                                color: AppColors.warning,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                SizedBox(height: context.h(11)),
                Text(
                  notification.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyLargeSemi(context)
                      .copyWith(color: colors.textPrimary),
                ),
                SizedBox(height: context.h(4)),
                Text(
                  notification.message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.body(context)
                      .copyWith(color: colors.textSecondary),
                ),
                if (_requiresOrderDecision) ...[
                  SizedBox(height: context.h(10)),
                  _orderDetails(
                    context,
                    order,
                    borderColor: colors.border,
                    textMuted: colors.textMuted,
                    textPrimary: colors.textPrimary,
                  ),
                ],
                SizedBox(height: context.h(9)),
                if (_requiresOrderDecision) ...[
                  SizedBox(height: context.h(9)),
                  if (_actionErrorMessage != null) ...[
                    Text(
                      _actionErrorMessage!,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodySmall(context).copyWith(
                        color: colors.danger,
                      ),
                    ),
                    if (_canContinueOffline) ...[
                      SizedBox(height: context.h(8)),
                      OutlinedButton.icon(
                        key: const ValueKey('continue-working-offline'),
                        onPressed: () => ref
                            .read(notificationProvider)
                            .deferIncomingOrderPrompt(
                              widget.notification.sourceId!,
                            ),
                        icon: const Icon(Icons.wifi_off_rounded),
                        label: const Text('Continue working offline'),
                      ),
                    ],
                    SizedBox(height: context.h(8)),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isProcessingOrder
                              ? null
                              : () => _decideAppOrder(accept: false),
                          icon: _isProcessingOrder && _processingAccept == false
                              ? _orderActionProgressIcon(context)
                              : Icon(Icons.close, size: context.h(16)),
                          label: const Text('Reject'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.danger,
                            side: const BorderSide(color: AppColors.danger),
                          ),
                        ),
                      ),
                      SizedBox(width: context.w(8)),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _isProcessingOrder
                              ? null
                              : () => _decideAppOrder(accept: true),
                          icon: _isProcessingOrder && _processingAccept == true
                              ? _orderActionProgressIcon(context)
                              : Icon(Icons.check, size: context.h(16)),
                          label: const Text('Accept'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ] else
                  Row(
                    children: [
                      Icon(
                        Icons.open_in_new_rounded,
                        size: context.h(14),
                        color: AppColors.primary,
                      ),
                      SizedBox(width: context.w(5)),
                      Text(
                        'View details',
                        style: AppTextStyles.bodySmallSemi(context).copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      if (notification.sourceId != null &&
                          notification.sourceId!.isNotEmpty)
                        Flexible(
                          child: Text(
                            notification.sourceId!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.end,
                            style: AppTextStyles.bodySmallSemi(context)
                                .copyWith(color: colors.textMuted),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _orderDetails(
    BuildContext context,
    OrderModel? order, {
    required Color borderColor,
    required Color textMuted,
    required Color textPrimary,
  }) {
    final labelStyle = AppTextStyles.bodySmallSemi(context).copyWith(
      color: textMuted,
      fontWeight: FontWeight.w600,
    );
    final valueStyle = AppTextStyles.body(context).copyWith(
      color: textPrimary,
    );

    if (order == null) {
      return Text(
        'Loading order details...',
        style: AppTextStyles.bodySmallSemi(context).copyWith(
          color: textMuted,
        ),
      );
    }

    Widget detailRow(String label, String value, {int maxLines = 1}) {
      return Padding(
        padding: EdgeInsets.only(bottom: context.h(4)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: context.w(66),
              child: Text('$label:', style: labelStyle),
            ),
            Expanded(
              child: Text(
                value.isEmpty ? 'Not available' : value,
                maxLines: maxLines,
                overflow: TextOverflow.ellipsis,
                style: valueStyle,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: EdgeInsets.all(context.w(10)),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(context.h(10)),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          detailRow('Customer', order.customerName.trim()),
          detailRow('Mobile', order.customerPhone.trim()),
          detailRow('Address', order.deliveryAddress.trim(), maxLines: 3),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: context.w(66),
                child: Text('Items:', style: labelStyle),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: order.items.isEmpty
                      ? [Text('No items listed', style: valueStyle)]
                      : [
                          for (final item in order.items)
                            Text(
                              '${item.quantity} x ${item.name}',
                              style: valueStyle,
                            ),
                        ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _relativeTime(DateTime date) {
    final elapsed = DateTime.now().difference(date);
    if (elapsed.inSeconds < 60) return 'Just now';
    if (elapsed.inMinutes < 60) return '${elapsed.inMinutes} min ago';
    if (elapsed.inHours < 24) return '${elapsed.inHours} hr ago';
    return '${elapsed.inDays} days ago';
  }
}
