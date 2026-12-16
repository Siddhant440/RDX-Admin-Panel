import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/router/app_router.dart';
import 'custom_button.dart';

class ContactSupportButton extends StatelessWidget {
  const ContactSupportButton({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomButton(
      label: 'Contact Support',
      onPressed: () => context.push(AppRoutes.contactSupport),
    );
  }
}
