import 'recaptcha_badge_visibility_stub.dart'
    if (dart.library.html) 'recaptcha_badge_visibility_web.dart' as platform;

void openExternalUrl(Uri uri) {
  platform.openExternalUrl(uri);
}
