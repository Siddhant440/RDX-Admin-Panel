import 'package:audioplayers/audioplayers.dart';

class NotificationSoundService {
  NotificationSoundService._();

  static final AudioPlayer _player = AudioPlayer();

  static Future<void> play() async {
    if (_player.state == PlayerState.playing) return;
    await _player.play(
      AssetSource('sounds/notification.wav'),
      volume: 0.7,
    );
  }

  static Future<void> stop() => _player.stop();
}
