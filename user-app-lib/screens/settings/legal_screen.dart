import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:rdx_app/models/legal_document_model.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../data/legal_documents_data.dart';
import '../../widgets/app_back_button.dart';

class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final gutter = context.screenGutter;
    const documents = LegalDocumentsData.documents;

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
        title: Text('Legal & Policies', style: AppTextStyles.h3(context)),
      ),
      body: ListView(
        padding: context.defaultScreenPadding(
          top: context.h(12),
          bottom: context.h(28),
        ),
        children: [
          _IntroCard(),
          SizedBox(height: context.h(22)),
          Text(
            'POLICIES',
            style: AppTextStyles.bodySmallSemi(context)
                .copyWith(letterSpacing: 0.8, color: AppColors.textMuted),
          ),
          SizedBox(height: context.h(12)),
          for (var i = 0; i < documents.length; i++) ...[
            _LegalDocumentTile(
              document: documents[i],
              onTap: () => context.push(
                AppRoutes.legalDetail,
                extra: documents[i].id,
              ),
            ),
            if (i < documents.length - 1) SizedBox(height: context.h(10)),
          ],
          SizedBox(height: context.h(28)),
          const _Footer(),
        ],
      ),
    );
  }
}

class _IntroCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.w(18)),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(context.w(16)),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: context.w(48),
            height: context.w(48),
            decoration: BoxDecoration(
              color: AppColors.primaryRed.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.gavel_rounded,
              color: AppColors.primaryRed,
              size: context.w(24),
            ),
          ),
          SizedBox(width: context.w(14)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your Trust Matters to Us',
                  style: AppTextStyles.h3(context),
                ),
                SizedBox(height: context.h(6)),
                Text(
                  'Learn about our policies and how we protect your experience with RDX.',
                  style: AppTextStyles.body(context)
                      .copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LegalDocumentTile extends StatelessWidget {
  const _LegalDocumentTile({
    required this.document,
    required this.onTap,
  });

  final LegalDocumentModel document;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(context.w(14)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(context.w(14)),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: context.w(14),
            vertical: context.h(14),
          ),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(context.w(14)),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: context.w(44),
                height: context.w(44),
                decoration: BoxDecoration(
                  color: AppColors.primaryRed.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  document.icon,
                  color: AppColors.primaryRed,
                  size: context.w(22),
                ),
              ),
              SizedBox(width: context.w(12)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      document.title,
                      style: AppTextStyles.bodyLargeSemi(context)
                          .copyWith(color: AppColors.textPrimary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: context.h(3)),
                    Text(
                      document.subtitle,
                      style: AppTextStyles.bodySmall(context)
                          .copyWith(color: AppColors.textMuted),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              SizedBox(width: context.w(8)),
              Icon(
                Icons.chevron_right,
                color: AppColors.textMuted,
                size: context.w(22),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          width: context.w(70),
          height: context.h(30),
          child: SvgPicture.asset(
            'assets/images/logo/rdx_logo_text.svg',
            fit: BoxFit.contain,
            colorFilter: const ColorFilter.mode(
              AppColors.textMuted,
              BlendMode.srcIn,
            ),
          ),
        ),
        SizedBox(height: context.h(4)),
        Text(
          'We Serve Passion',
          style: AppTextStyles.bodySmall(context)
              .copyWith(color: AppColors.textMuted),
        ),
        SizedBox(height: context.h(10)),
        Text(
          '© ${DateTime.now().year} RDX. All rights reserved.',
          style: AppTextStyles.caption(context)
              .copyWith(color: AppColors.textMuted),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
