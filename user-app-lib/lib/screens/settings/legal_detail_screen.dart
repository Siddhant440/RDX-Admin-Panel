import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:rdx_app/models/legal_document_model.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../data/legal_documents_data.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/custom_button.dart';

class LegalDetailScreen extends StatelessWidget {
  final String documentId;

  const LegalDetailScreen({
    super.key,
    required this.documentId,
  });

  @override
  Widget build(BuildContext context) {
    final document = LegalDocumentsData.byId(documentId);
    final gutter = context.screenGutter;

    if (document == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          elevation: 0,
          centerTitle: true,
          leading: Padding(
            padding: EdgeInsets.only(left: gutter),
            child: const AppBackButton(),
          ),
          title: Text('Legal', style: AppTextStyles.h3(context)),
        ),
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(context.w(24)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.description_outlined,
                  size: context.w(48),
                  color: AppColors.textMuted,
                ),
                SizedBox(height: context.h(12)),
                Text(
                  'This document could not be found.',
                  style: AppTextStyles.bodyLarge(context),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: context.h(16)),
                TextButton(
                  onPressed: () => context.pop(),
                  child: Text(
                    'Go back',
                    style: AppTextStyles.bodySemi(context)
                        .copyWith(color: AppColors.primaryRedDark),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        leading: Padding(
          padding: EdgeInsets.only(left: gutter),
          child: const AppBackButton(),
        ),
        title: Text(
          document.title,
          style: AppTextStyles.h3(context),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: ListView(
        padding: context.defaultScreenPadding(
          top: context.h(8),
          bottom: context.h(28),
        ),
        children: [
          _DocumentHeader(document: document),
          SizedBox(height: context.h(20)),
          for (var i = 0; i < document.sections.length; i++) ...[
            _SectionBlock(section: document.sections[i]),
            if (i < document.sections.length - 1)
              SizedBox(height: context.h(18)),
          ],
          SizedBox(height: context.h(28)),
          const _SupportCard(),
        ],
      ),
    );
  }
}

class _DocumentHeader extends StatelessWidget {
  const _DocumentHeader({required this.document});

  final LegalDocumentModel document;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.w(16)),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(context.w(14)),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: context.w(40),
                height: context.w(40),
                decoration: BoxDecoration(
                  color: AppColors.primaryRedDark.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  document.icon,
                  color: AppColors.primaryRedDark,
                  size: context.w(20),
                ),
              ),
              SizedBox(width: context.w(12)),
              Expanded(
                child: Text(
                  document.title,
                  style: AppTextStyles.h3(context),
                ),
              ),
            ],
          ),
          SizedBox(height: context.h(10)),
          Text(
            document.subtitle,
            style: AppTextStyles.body(context)
                .copyWith(color: AppColors.textSecondary),
          ),
          SizedBox(height: context.h(12)),
          Wrap(
            spacing: context.w(10),
            runSpacing: context.h(6),
            children: [
              _MetaChip(
                icon: Icons.calendar_today_outlined,
                label: 'Updated ${document.lastUpdated}',
              ),
              if (document.version != null)
                _MetaChip(
                  icon: Icons.tag_outlined,
                  label: 'v${document.version}',
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: context.w(10),
        vertical: context.h(5),
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(context.w(20)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: context.w(12), color: AppColors.textMuted),
          SizedBox(width: context.w(6)),
          Text(
            label,
            style: AppTextStyles.caption(context)
                .copyWith(color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

class _SectionBlock extends StatelessWidget {
  const _SectionBlock({required this.section});

  final LegalSection section;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          section.title,
          style: AppTextStyles.bodyLargeSemi(context)
              .copyWith(color: AppColors.textPrimary, height: 1.35),
        ),
        SizedBox(height: context.h(8)),
        Text(
          section.body,
          style: AppTextStyles.body(context).copyWith(
            color: AppColors.textSecondary,
            height: 1.55,
          ),
        ),
        if (section.subsections != null && section.subsections!.isNotEmpty) ...[
          SizedBox(height: context.h(12)),
          for (final sub in section.subsections!) ...[
            Padding(
              padding: EdgeInsets.only(left: context.w(8)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sub.title,
                    style: AppTextStyles.bodySemi(context)
                        .copyWith(color: AppColors.textPrimary),
                  ),
                  SizedBox(height: context.h(4)),
                  Text(
                    sub.body,
                    style: AppTextStyles.body(context).copyWith(
                      color: AppColors.textSecondary,
                      height: 1.5,
                    ),
                  ),
                  SizedBox(height: context.h(10)),
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _SupportCard extends StatelessWidget {
  const _SupportCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.w(16)),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(context.w(14)),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Need help understanding this policy?',
            style: AppTextStyles.bodyLargeSemi(context),
          ),
          SizedBox(height: context.h(6)),
          Text(
            'Our support team can help with questions about orders, refunds, and account issues. For formal legal matters, use the channels described in Contact for Legal Queries.',
            style: AppTextStyles.body(context)
                .copyWith(color: AppColors.textSecondary),
          ),
          SizedBox(height: context.h(14)),
          CustomButton(
            label: 'Contact Support',
            type: CustomButtonType.secondary,
            onPressed: () => context.push(AppRoutes.helpCenter),
          ),
        ],
      ),
    );
  }
}
