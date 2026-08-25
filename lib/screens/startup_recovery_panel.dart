import 'package:flutter/material.dart';

import 'startup_coordinator.dart';

class StartupRecoveryPanel extends StatelessWidget {
  const StartupRecoveryPanel({
    Key? key,
    required this.status,
    required this.recoveryActions,
    required this.onRetry,
    required this.onSwitchLine,
    required this.onEnterOffline,
    this.currentLine = '',
    this.error,
    this.message,
  }) : super(key: key);

  final StartupStatus status;
  final Set<StartupRecoveryAction> recoveryActions;
  final String currentLine;
  final Object? error;
  final String? message;
  final VoidCallback onRetry;
  final VoidCallback onSwitchLine;
  final VoidCallback onEnterOffline;

  @override
  Widget build(BuildContext context) {
    final recovering = status == StartupStatus.recoveryRequired;
    final errorText = error?.toString() ?? '';
    final title = message ??
        (recovering
            ? errorText.contains('TimeoutException')
                ? '连接服务器超时'
                : '无法连接服务器'
            : '正在连接服务器…');

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (!recovering) const CircularProgressIndicator(),
            if (!recovering) const SizedBox(height: 20),
            Text(title, textAlign: TextAlign.center),
            if (recovering && errorText.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                errorText,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (currentLine.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                '当前线路：$currentLine',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (recoveryActions.isNotEmpty) ...[
              const SizedBox(height: 20),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (recoveryActions.contains(StartupRecoveryAction.retry))
                    OutlinedButton(
                      onPressed: onRetry,
                      child: const Text('重试'),
                    ),
                  if (recoveryActions
                      .contains(StartupRecoveryAction.switchLine))
                    OutlinedButton(
                      onPressed: onSwitchLine,
                      child: const Text('切换线路'),
                    ),
                  if (recoveryActions
                      .contains(StartupRecoveryAction.enterOffline))
                    TextButton(
                      onPressed: onEnterOffline,
                      child: const Text('离线进入'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
