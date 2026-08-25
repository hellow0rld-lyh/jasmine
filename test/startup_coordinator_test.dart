import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jasmine/screens/startup_coordinator.dart';

void main() {
  group('StartupCoordinator', () {
    test('local initialization failure is recoverable without remote login',
        () async {
      var remoteAttempts = 0;
      final coordinator = StartupCoordinator(
        initializeLocal: () async => throw StateError('local storage'),
        authenticateRemote: () async => remoteAttempts++,
      );

      await coordinator.start();

      expect(coordinator.status, StartupStatus.recoveryRequired);
      expect(coordinator.lastError, isA<StateError>());
      expect(remoteAttempts, 0);
    });

    test('local initialization reaches recovery when remote login hangs', () async {
      final remoteStarted = Completer<void>();
      final remote = Completer<void>();
      final coordinator = StartupCoordinator(
        initializeLocal: () async {},
        authenticateRemote: () async {
          remoteStarted.complete();
          return remote.future;
        },
        remoteTimeout: const Duration(milliseconds: 20),
      );

      final startup = coordinator.start();
      await remoteStarted.future;

      // A remote request must be bounded; startup cannot leave the init screen
      // waiting forever when local initialization has already completed.
      await expectLater(
        startup.timeout(const Duration(milliseconds: 500)),
        completes,
      );
      expect(coordinator.status, StartupStatus.recoveryRequired);

      // Complete the abandoned request so the test does not retain an open
      // future. Its result must not change the recovery state.
      remote.complete();
      await Future<void>.delayed(Duration.zero);
      expect(coordinator.status, StartupStatus.recoveryRequired);
    });

    test('network failure exposes retry, switch-line, and offline actions',
        () async {
      final coordinator = StartupCoordinator(
        initializeLocal: () async {},
        authenticateRemote: () async {
          throw const SocketException('offline');
        },
        remoteTimeout: const Duration(milliseconds: 20),
      );

      await coordinator.start();

      expect(
        coordinator.recoveryActions,
        containsAll(<StartupRecoveryAction>[
          StartupRecoveryAction.retry,
          StartupRecoveryAction.switchLine,
          StartupRecoveryAction.enterOffline,
        ]),
      );
    });

    test('slow remote login exposes recovery actions before timeout', () async {
      final remote = Completer<void>();
      final coordinator = StartupCoordinator(
        initializeLocal: () async {},
        authenticateRemote: () => remote.future,
        recoveryDelay: const Duration(milliseconds: 10),
        remoteTimeout: const Duration(milliseconds: 200),
      );

      final startup = coordinator.start();
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(coordinator.status, StartupStatus.initializing);
      expect(
        coordinator.recoveryActions,
        containsAll(<StartupRecoveryAction>[
          StartupRecoveryAction.retry,
          StartupRecoveryAction.switchLine,
          StartupRecoveryAction.enterOffline,
        ]),
      );

      coordinator.enterOffline();
      expect(coordinator.status, StartupStatus.offline);
      remote.complete();
      await startup;
      expect(coordinator.status, StartupStatus.offline);
    });

    test('repeated retry does not start concurrent attempts', () async {
      var attempts = 0;
      final retryStarted = Completer<void>();
      final retryResult = Completer<void>();
      final coordinator = StartupCoordinator(
        initializeLocal: () async {},
        authenticateRemote: () async {
          attempts++;
          if (attempts == 1) {
            throw const SocketException('first failure');
          }
          retryStarted.complete();
          return retryResult.future;
        },
      );

      await coordinator.start();
      final retry = coordinator.retry();
      await retryStarted.future;
      final repeatedRetry = coordinator.retry();

      expect(attempts, 2);

      retryResult.complete();
      await Future.wait(<Future<void>>[retry, repeatedRetry]);
      expect(coordinator.status, StartupStatus.ready);
    });

    test('late result from a timed-out attempt cannot overwrite a retry',
        () async {
      var attempts = 0;
      final firstStarted = Completer<void>();
      final firstResult = Completer<void>();
      final secondStarted = Completer<void>();
      final secondResult = Completer<void>();
      final coordinator = StartupCoordinator(
        initializeLocal: () async {},
        authenticateRemote: () async {
          attempts++;
          if (attempts == 1) {
            firstStarted.complete();
            return firstResult.future;
          }
          secondStarted.complete();
          return secondResult.future;
        },
        remoteTimeout: const Duration(milliseconds: 20),
      );

      final initial = coordinator.start();
      await firstStarted.future;
      await initial;
      expect(coordinator.status, StartupStatus.recoveryRequired);

      final retry = coordinator.retry();
      await secondStarted.future;

      // The original request can finish after its timeout, but it is stale.
      firstResult.complete();
      await Future<void>.delayed(Duration.zero);
      expect(coordinator.status, StartupStatus.initializing);

      secondResult.complete();
      await retry;
      expect(coordinator.status, StartupStatus.ready);
    });

    test('disposing during local initialization prevents remote work', () async {
      final local = Completer<void>();
      var remoteAttempts = 0;
      final coordinator = StartupCoordinator(
        initializeLocal: () => local.future,
        authenticateRemote: () async => remoteAttempts++,
      );

      final startup = coordinator.start();
      coordinator.dispose();
      local.complete();
      await startup;

      expect(remoteAttempts, 0);
    });

    test('only the newest forced restart can publish coordinator state',
        () async {
      final attempts = <Completer<void>>[];
      final coordinator = StartupCoordinator(
        initializeLocal: () async {},
        authenticateRemote: () {
          final attempt = Completer<void>();
          attempts.add(attempt);
          return attempt.future;
        },
      );

      final initial = coordinator.start();
      await Future<void>.delayed(Duration.zero);
      final second = coordinator.restart();
      final third = coordinator.restart();
      expect(attempts, hasLength(3));

      attempts[0].complete();
      attempts[1].complete();
      await Future.wait(<Future<void>>[initial, second]);
      expect(coordinator.status, StartupStatus.initializing);

      attempts[2].complete();
      await third;
      expect(coordinator.status, StartupStatus.ready);
    });
  });
}
