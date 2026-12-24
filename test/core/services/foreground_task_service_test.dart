import 'package:astro_user/core/services/foreground_task_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ForegroundTaskService.shouldAllowStop (astro_user)', () {
    test('allows stop when no owner is active', () {
      expect(
        ForegroundTaskService.shouldAllowStop(
          activeType: null,
          activeSessionId: null,
          ownerType: 'Chat',
        ),
        isTrue,
      );
    });

    test('blocks Chat stop from killing active Call FGS', () {
      expect(
        ForegroundTaskService.shouldAllowStop(
          activeType: 'Call',
          activeSessionId: 885,
          ownerType: 'Chat',
        ),
        isFalse,
      );
    });

    test('blocks Chat stop from killing active Live FGS', () {
      expect(
        ForegroundTaskService.shouldAllowStop(
          activeType: 'Live',
          activeSessionId: 42,
          ownerType: 'Chat',
        ),
        isFalse,
      );
    });

    test('blocks stale Call session stop from killing newer active Call FGS', () {
      expect(
        ForegroundTaskService.shouldAllowStop(
          activeType: 'Call',
          activeSessionId: 907,
          ownerType: 'Call',
          expectedSessionId: 906,
        ),
        isFalse,
      );
    });

    test('allows matching Call session stop', () {
      expect(
        ForegroundTaskService.shouldAllowStop(
          activeType: 'Call',
          activeSessionId: 907,
          ownerType: 'Call',
          expectedSessionId: 907,
        ),
        isTrue,
      );
    });

    test('allows explicit unconditional stop (e.g. logout)', () {
      expect(
        ForegroundTaskService.shouldAllowStop(
          activeType: 'Call',
          activeSessionId: 907,
        ),
        isTrue,
      );
    });
  });
}
