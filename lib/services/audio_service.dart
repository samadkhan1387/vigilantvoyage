import 'dart:async';
import 'package:audioplayers/audioplayers.dart';

class AudioService {
  static final AudioService _instance = AudioService._internal();
  factory AudioService() => _instance;
  AudioService._internal();

  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isPlaying = false;
  bool _isContinuousPlaying = false;
  double _volume = 1.0; // Set to maximum volume (high)
  Timer? _continuousTimer;

  // Getters
  bool get isPlaying => _isPlaying;
  bool get isContinuousPlaying => _isContinuousPlaying;
  double get volume => _volume;

  /// Play alert sound once
  Future<void> playAlert() async {
    try {
      await _audioPlayer.setVolume(_volume); // Ensure high volume
      await _audioPlayer.play(AssetSource('sounds/alert.mp3'));
      _isPlaying = true;
    } catch (e) {
      print('Error playing alert sound: $e');
    }
  }

  /// Start continuous alert sound playback
  Future<void> startContinuousAlert() async {
    if (_isContinuousPlaying) return;

    try {
      _isContinuousPlaying = true;

      // Set volume to high before playing
      await _audioPlayer.setVolume(_volume);

      // Play the first alert immediately
      await _audioPlayer.play(AssetSource('sounds/alert.mp3'));
      _isPlaying = true;

      // Set up timer to repeat the alert every 2 seconds
      _continuousTimer =
          Timer.periodic(const Duration(seconds: 2), (timer) async {
        if (_isContinuousPlaying) {
          try {
            await _audioPlayer
                .setVolume(_volume); // Ensure high volume on each play
            await _audioPlayer.play(AssetSource('sounds/alert.mp3'));
            _isPlaying = true;
          } catch (e) {
            print('Error playing continuous alert: $e');
          }
        }
      });
    } catch (e) {
      print('Error starting continuous alert: $e');
      _isContinuousPlaying = false;
    }
  }

  /// Stop continuous alert sound playback
  Future<void> stopContinuousAlert() async {
    try {
      _isContinuousPlaying = false;
      _continuousTimer?.cancel();
      _continuousTimer = null;

      if (_isPlaying) {
        await _audioPlayer.stop();
        _isPlaying = false;
      }
    } catch (e) {
      print('Error stopping continuous alert: $e');
    }
  }

  /// Play warning sound
  Future<void> playWarning() async {
    try {
      await _audioPlayer.setVolume(_volume); // Ensure high volume
      await _audioPlayer.play(AssetSource('sounds/warning.mp3'));
      _isPlaying = true;
    } catch (e) {
      print('Error playing warning sound: $e');
    }
  }

  /// Stop audio
  Future<void> stop() async {
    try {
      await stopContinuousAlert(); // Stop continuous playback if running
      await _audioPlayer.stop();
      _isPlaying = false;
    } catch (e) {
      print('Error stopping audio: $e');
    }
  }

  /// Set volume
  Future<void> setVolume(double volume) async {
    try {
      await _audioPlayer.setVolume(volume.clamp(0.0, 1.0));
      _volume = volume.clamp(0.0, 1.0);
    } catch (e) {
      print('Error setting volume: $e');
    }
  }

  /// Dispose resources
  void dispose() {
    _continuousTimer?.cancel();
    _audioPlayer.dispose();
  }
}
