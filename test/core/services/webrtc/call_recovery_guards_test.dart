import 'package:astro_user/core/services/webrtc/call_recovery_guards.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CallRecoveryGuards (astro_user)', () {
    test('allows recovery when focus is lost and no external MODE_IN_CALL active', () {
      expect(
        CallRecoveryGuards.shouldAttemptAudioAnomalyRecovery(
          silencedBySystem: false,
          attemptedAlready: false,
          localMuted: false,
          mode: 3,
          communicationDevice: 'SPEAKER(2)',
          focusHeld: false,
        ),
        isTrue,
      );
    });

    test('blocks recovery when external GSM call holds MODE_IN_CALL(2)', () {
      expect(
        CallRecoveryGuards.shouldAttemptAudioAnomalyRecovery(
          silencedBySystem: false,
          attemptedAlready: false,
          localMuted: false,
          mode: 2,
          communicationDevice: null,
          focusHeld: false,
        ),
        isFalse,
      );
    });

    test('blocks recovery when silencedBySystem or already attempted', () {
      expect(
        CallRecoveryGuards.shouldAttemptAudioAnomalyRecovery(
          silencedBySystem: true,
          attemptedAlready: false,
          localMuted: true,
          mode: 0,
          communicationDevice: null,
          focusHeld: false,
        ),
        isFalse,
      );
      expect(
        CallRecoveryGuards.shouldAttemptAudioAnomalyRecovery(
          silencedBySystem: false,
          attemptedAlready: true,
          localMuted: false,
          mode: 0,
          communicationDevice: null,
          focusHeld: false,
        ),
        isFalse,
      );
    });

    test('returns false when route, focus, mode, and track are all healthy', () {
      expect(
        CallRecoveryGuards.shouldAttemptAudioAnomalyRecovery(
          silencedBySystem: false,
          attemptedAlready: false,
          localMuted: false,
          mode: 3,
          communicationDevice: 'SPEAKER(2)',
          focusHeld: true,
        ),
        isFalse,
      );
    });
  });
}
