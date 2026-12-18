import 'package:web/web.dart' as web;

void setRecaptchaBadgeHidden(bool hidden) {
  final body = web.document.body;
  if (body == null) return;

  if (hidden) {
    body.classList.add('recaptcha-badge-hidden');
  } else {
    body.classList.remove('recaptcha-badge-hidden');
  }
}

void openExternalUrl(Uri uri) {
  web.window.open(uri.toString(), '_blank', 'noopener,noreferrer');
}
