import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// The cue: a tone and a buzz, so a session works with the phone in a pocket
/// and the eyes somewhere else. Sound and vibration are separate settings.
class Cues {
  Cues() : _player = AudioPlayer();

  final AudioPlayer _player;

  Future<void> _play(String asset, bool sound) async {
    if (!sound) return;
    try {
      await _player.stop();
      await _player.play(AssetSource(asset));
    } catch (_) {
      // A silent phone is not a broken session: the buzz and the screen
      // still carry the cue.
    }
  }

  Future<void> squeeze({required bool sound, required bool vibrate}) async {
    await _play('audio/cue_squeeze.wav', sound);
    if (vibrate) await HapticFeedback.mediumImpact();
  }

  Future<void> release({required bool sound, required bool vibrate}) async {
    await _play('audio/cue_release.wav', sound);
    if (vibrate) await HapticFeedback.lightImpact();
  }

  Future<void> done({required bool sound, required bool vibrate}) async {
    await _play('audio/cue_done.wav', sound);
    if (vibrate) {
      await HapticFeedback.heavyImpact();
      await Future<void>.delayed(const Duration(milliseconds: 140));
      await HapticFeedback.heavyImpact();
    }
  }

  Future<void> dispose() async {
    try {
      await _player.dispose();
    } catch (_) {
      // Nothing to release.
    }
  }
}
