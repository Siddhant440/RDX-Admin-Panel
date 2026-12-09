import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
// import 'package:rdx_admin/core/utils/image_debug_logger.dart';

void main() {
  test('redacts tokens from all URLs in image load errors', () {
    final messages = <String>[];
    final originalDebugPrint = debugPrint;
    debugPrint = (message, {wrapWidth}) {
      if (message != null) messages.add(message);
    };

    try {
      // debugLogImageLoadFailure(
      //   source: 'test',
      //   recordId: 'item',
      //   imageUrl: 'https://storage.example/current.jpg?token=current-secret',
      //   error: Exception(
      //     'Request failed for '
      //     'https://storage.example/previous.jpg?token=previous-secret',
      //   ),
      // );
    } finally {
      debugPrint = originalDebugPrint;
    }

    final output = messages.join('\n');
    expect(output, isNot(contains('current-secret')));
    expect(output, isNot(contains('previous-secret')));
    expect(output, contains('[redacted query keys: token]'));
  });
}
