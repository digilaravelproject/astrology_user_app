import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:vibration/vibration.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'diagnostics/audio_debug_logger.dart';
import 'webrtc/native_audio_router.dart';

class SoundVibrationService {
  static final SoundVibrationService _instance = SoundVibrationService._internal();
  factory SoundVibrationService() => _instance;
  SoundVibrationService._internal();

  AudioPlayer? _audioPlayer;

  int _playId = 0;

  /// Play a sound from assets.
  /// Example: [soundName] = 'incoming_ring' (resolves to 'audio/incoming_ring.mp3')
  Future<void> playSound(String soundName, {bool loop = false}) async {
    try {
      await stopSound();
      
      _playId++;
      final int currentPlayId = _playId;
      
      final player = AudioPlayer();
      _audioPlayer = player;
      
      String assetPath = soundName;
      if (!soundName.contains('/') && !soundName.contains('.')) {
        assetPath = 'audio/$soundName.mp3';
      }

      final audioContext = await _buildRingtoneAudioContext();
      if (_playId != currentPlayId || _audioPlayer != player) {
        await player.dispose();
        return;
      }

      await player.play(AssetSource(assetPath), ctx: audioContext);
      
      if (_playId != currentPlayId || _audioPlayer != player) {
        // stopSound() was called while we were waiting for native play to start
        await player.stop();
        await player.dispose();
        return;
      }
      
      if (loop) {
        await _audioPlayer?.setReleaseMode(ReleaseMode.loop);
      } else {
        await _audioPlayer?.setReleaseMode(ReleaseMode.release);
      }
      
      debugPrint('SoundVibrationService: Playing sound $assetPath (loop: $loop)');
      AudioDebugLogger.instance.logAsync(
        'SoundVibration',
        'playSound',
        extra: {'asset': assetPath, 'loop': loop},
      );
    } catch (e) {
      debugPrint('SoundVibrationService error playing sound: $e');
    }
  }

  bool _isStopping = false;

  /// Stop the playing sound.
  Future<void> stopSound() async {
    if (_isStopping || _audioPlayer == null) return;
    _isStopping = true;
    try {
      final player = _audioPlayer;
      _audioPlayer = null;
      await player?.stop();
      await player?.dispose();
      debugPrint('SoundVibrationService: Sound stopped');
      AudioDebugLogger.instance.logAsync('SoundVibration', 'stopSound');
    } catch (e) {
      debugPrint('SoundVibrationService error stopping sound: $e');
    } finally {
      _isStopping = false;
    }
  }

  /// Start device vibration.
  Future<void> startVibration({List<int> pattern = const [500, 1000, 500, 1000], int repeat = 0}) async {
    try {
      if (await Vibration.hasVibrator()) {
        await Vibration.vibrate(pattern: pattern, repeat: repeat);
        debugPrint('SoundVibrationService: Vibration started');
      }
    } catch (e) {
      debugPrint('SoundVibrationService error starting vibration: $e');
    }
  }

  /// Stop device vibration.
  Future<void> stopVibration() async {
    try {
      await Vibration.cancel();
      debugPrint('SoundVibrationService: Vibration stopped');
    } catch (e) {
      debugPrint('SoundVibrationService error stopping vibration: $e');
    }
  }

  bool _isRinging = false;

  Future<AudioContext?> _buildRingtoneAudioContext() async {
    if (kIsWeb) return null;
    if (Platform.isAndroid) {
      bool callAudioActive = false;
      bool currentSpeakerOn = false;
      try {
        final snap = await NativeAudioRouter.getAudioStateSnapshot();
        callAudioActive = snap['isCallAudioActive'] == true;
        currentSpeakerOn = snap['isSpeakerphoneOn'] == true;
      } catch (_) {}

      return AudioContext(
        android: AudioContextAndroid(
          isSpeakerphoneOn: callAudioActive ? currentSpeakerOn : false,
          stayAwake: false,
          contentType: AndroidContentType.sonification,
          usageType: callAudioActive
              ? AndroidUsageType.voiceCommunicationSignalling
              : AndroidUsageType.notificationRingtone,
          // Never request permanent AUDIOFOCUS_GAIN during active/outgoing call setup,
          // which triggers AUDIOFOCUS_LOSS(-1) on AudioRouter and mutes/unfocuses VoIP audio.
          audioFocus: callAudioActive
              ? AndroidAudioFocus.none
              : AndroidAudioFocus.gainTransientMayDuck,
          audioMode: callAudioActive
              ? AndroidAudioMode.inCommunication
              : AndroidAudioMode.normal,
        ),
        iOS: AudioContextIOS(
          category: callAudioActive
              ? AVAudioSessionCategory.playAndRecord
              : AVAudioSessionCategory.playback,
          options: {AVAudioSessionOptions.mixWithOthers},
        ),
      );
    }
    return AudioContext(
      iOS: AudioContextIOS(
        category: AVAudioSessionCategory.playback,
        options: {AVAudioSessionOptions.mixWithOthers},
      ),
    );
  }

  /// Trigger a single subtle soft haptic tap (bilkul na ke barabar)
  Future<void> triggerSoftTap() async {
    try {
      await HapticFeedback.lightImpact();
    } catch (_) {}
    try {
      if (await Vibration.hasVibrator()) {
        if (await Vibration.hasAmplitudeControl()) {
          await Vibration.vibrate(duration: 30, amplitude: 25);
        } else {
          await Vibration.vibrate(duration: 25);
        }
      }
    } catch (e) {
      debugPrint('SoundVibrationService error in triggerSoftTap: $e');
    }
  }

  /// Helper to start both sound and vibration (e.g. for incoming/outgoing ringtones)
  /// [continuousVibrate]: If false (default), only triggers a single subtle soft tap on start,
  /// preventing heavy, aggressive continuous phone vibrations while waiting for a request.
  Future<void> startRingtone(
    String soundName, {
    bool loop = true,
    bool vibrate = true,
    bool continuousVibrate = false,
  }) async {
    _isRinging = true;
    await playSound(soundName, loop: loop);
    if (vibrate && _isRinging) {
      if (continuousVibrate) {
        await startVibration(pattern: const [500, 1000, 500, 1000], repeat: 0);
      } else {
        await triggerSoftTap();
      }
    }
  }

  /// Helper to stop both sound and vibration
  Future<void> stopRingtone() async {
    _isRinging = false;
    await stopSound();
    await stopVibration();
  }
}
