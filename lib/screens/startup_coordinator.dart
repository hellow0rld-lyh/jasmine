import 'dart:async';

import 'package:flutter/foundation.dart';

enum StartupStatus {
  initializing,
  ready,
  recoveryRequired,
  offline,
}

enum StartupRecoveryAction {
  retry,
  switchLine,
  enterOffline,
}

class StartupCoordinator extends ChangeNotifier {
  StartupCoordinator({
    required Future<void> Function() initializeLocal,
    required Future<void> Function() authenticateRemote,
    this.remoteTimeout = const Duration(seconds: 8),
  })  : _initializeLocal = initializeLocal,
        _authenticateRemote = authenticateRemote;

  final Future<void> Function() _initializeLocal;
  final Future<void> Function() _authenticateRemote;
  final Duration remoteTimeout;

  StartupStatus _status = StartupStatus.initializing;
  Object? _lastError;
  Future<void>? _activeRemoteAttempt;
  var _attemptGeneration = 0;

  StartupStatus get status => _status;
  Object? get lastError => _lastError;

  Set<StartupRecoveryAction> get recoveryActions =>
      _status == StartupStatus.recoveryRequired
          ? const <StartupRecoveryAction>{
              StartupRecoveryAction.retry,
              StartupRecoveryAction.switchLine,
              StartupRecoveryAction.enterOffline,
            }
          : const <StartupRecoveryAction>{};

  Future<void> start() async {
    _setStatus(StartupStatus.initializing);
    try {
      await _initializeLocal();
    } catch (error) {
      _lastError = error;
      _setStatus(StartupStatus.recoveryRequired);
      return;
    }
    await retry();
  }

  Future<void> retry() {
    final active = _activeRemoteAttempt;
    if (active != null) return active;

    final generation = ++_attemptGeneration;
    _lastError = null;
    _setStatus(StartupStatus.initializing);

    late final Future<void> tracked;
    tracked = _runRemoteAttempt(generation).whenComplete(() {
      if (identical(_activeRemoteAttempt, tracked)) {
        _activeRemoteAttempt = null;
      }
    });
    _activeRemoteAttempt = tracked;
    return tracked;
  }

  void enterOffline() {
    _attemptGeneration++;
    _setStatus(StartupStatus.offline);
  }

  Future<void> _runRemoteAttempt(int generation) async {
    try {
      await _authenticateRemote().timeout(remoteTimeout);
      if (generation != _attemptGeneration) return;
      _setStatus(StartupStatus.ready);
    } catch (error) {
      if (generation != _attemptGeneration) return;
      _lastError = error;
      _setStatus(StartupStatus.recoveryRequired);
    }
  }

  void _setStatus(StartupStatus value) {
    if (_status == value) return;
    _status = value;
    notifyListeners();
  }
}
