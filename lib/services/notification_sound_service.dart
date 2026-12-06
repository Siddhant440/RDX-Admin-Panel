import 'package:audioplayers/audioplayers.dart';

class NotificationSoundService {
  NotificationSoundService._();

  static final AudioPlayer _player = AudioPlayer();
  static final AudioPlayer _orderAlertPlayer = AudioPlayer();
  static Future<void> _orderAlertQueue = Future<void>.value();
  static bool _orderAlertRequested = false;
  static bool _orderAlertPlayerConfigured = false;
  static final AudioContext _orderAlertAudioContext = AudioContext(
    android: AudioContextAndroid(
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.alarm,
      audioFocus: AndroidAudioFocus.gainTransient,
    ),
    iOS: AudioContextIOS(category: AVAudioSessionCategory.playback),
  );

  static Future<void> play() async {
    if (_player.state == PlayerState.playing) return;
    await _player.play(
      AssetSource('sounds/notification.wav'),
      volume: 0.7,
    );
  }

  static Future<void> stop() => _player.stop();

  static Future<void> _queueOrderAlertOperation(
    Future<void> Function() operation,
  ) {
    final result = _orderAlertQueue.then((_) => operation());
    // Keep the queue usable; the returned future still reports to the caller.
    _orderAlertQueue = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {},
    );
    return result;
  }

  static Future<void> playOrderAlert() {
    _orderAlertRequested = true;
    return _queueOrderAlertOperation(() async {
      if (!_orderAlertRequested ||
          _orderAlertPlayer.state == PlayerState.playing) {
        return;
      }

      if (!_orderAlertPlayerConfigured) {
        await _orderAlertPlayer.setAudioContext(_orderAlertAudioContext);
        if (!_orderAlertRequested) return;
        await _orderAlertPlayer.setReleaseMode(ReleaseMode.loop);
        if (!_orderAlertRequested) return;
        _orderAlertPlayerConfigured = true;
      }

      if (!_orderAlertRequested) return;
      await _orderAlertPlayer.play(
        AssetSource('sounds/new-order.wav'),
        volume: 1.0,
      );
    });
  }

  static Future<void> stopOrderAlert() {
    _orderAlertRequested = false;
    return _queueOrderAlertOperation(() async {
      if (!_orderAlertRequested) await _orderAlertPlayer.stop();
    });
  }
}
