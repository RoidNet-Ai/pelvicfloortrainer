import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// The cue: a tone and a buzz, so a session works with the phone in a pocket
/// and the eyes somewhere else. Sound and vibration are separate settings.
class Cues {
  Cues() : _muted = false;

  /// A cue set that makes no sound: used where there is no audio platform,
  /// so the session screen can still be rendered and tested.
  Cues.silent() : _muted = true;

  final bool _muted;
  AudioPlayer? _player;

  Future<void> _play(String asset, bool sound) async {
    if (_muted || !sound) return;
    try {
      final player = _player ??= AudioPlayer();
      await player.stop();
      await player.play(AssetSource(asset));
    } catch (_) {
      // A silent phone is not a broken session: the buzz and the screen
      // still carry the cue.
    }
  }

  Future<void> squeeze({required bool sound, required bool vibrate}) async {
    await _play('audio/cue_squeeze.wav', sound);
    if (_muted) return;
    if (vibrate) await HapticFeedback.mediumImpact();
  }

  Future<void> release({required bool sound, required bool vibrate}) async {
    await _play('audio/cue_release.wav', sound);
    if (_muted) return;
    if (vibrate) await HapticFeedback.lightImpact();
  }

  Future<void> done({required bool sound, required bool vibrate}) async {
    await _play('audio/cue_done.wav', sound);
    if (_muted) return;
    if (vibrate) {
      await HapticFeedback.heavyImpact();
      await Future<void>.delayed(const Duration(milliseconds: 140));
      await HapticFeedback.heavyImpact();
    }
  }

  Future<void> dispose() async {
    try {
      await _player?.dispose();
    } catch (_) {
      // Nothing to release.
    }
  }
}
