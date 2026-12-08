import 'package:flutter/material.dart';
import 'rdx_notice_dialog.dart';

Future<bool> confirmDiscardUnsavedChanges(BuildContext context) async {
  final discard = await RdxNoticeDialog.showConfirmation(
    context,
    title: 'Discard unsaved changes?',
    message: 'Your changes have not been saved. Do you want to discard them?',
    cancelButtonLabel: 'Keep editing',
    confirmButtonLabel: 'Discard',
  );
  return discard == true;
}
