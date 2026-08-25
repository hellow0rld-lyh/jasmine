import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jasmine/screens/startup_coordinator.dart';
import 'package:jasmine/screens/startup_recovery_panel.dart';

void main() {
  testWidgets('recovery panel offers retry, switch line, and offline entry',
      (tester) async {
    var retried = false;
    var switched = false;
    var enteredOffline = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StartupRecoveryPanel(
            status: StartupStatus.recoveryRequired,
            currentLine: 'api.example.com',
            error: const TimeoutExceptionForTest(),
            recoveryActions: const <StartupRecoveryAction>{
              StartupRecoveryAction.retry,
              StartupRecoveryAction.switchLine,
              StartupRecoveryAction.enterOffline,
            },
            onRetry: () => retried = true,
            onSwitchLine: () => switched = true,
            onEnterOffline: () => enteredOffline = true,
          ),
        ),
      ),
    );

    expect(find.text('连接服务器超时'), findsOneWidget);
    expect(find.textContaining('remote login'), findsOneWidget);
    expect(find.text('当前线路：api.example.com'), findsOneWidget);

    await tester.tap(find.text('重试'));
    await tester.tap(find.text('切换线路'));
    await tester.tap(find.text('离线进入'));

    expect(retried, isTrue);
    expect(switched, isTrue);
    expect(enteredOffline, isTrue);
  });
}

class TimeoutExceptionForTest implements Exception {
  const TimeoutExceptionForTest();

  @override
  String toString() => 'TimeoutException: remote login';
}
