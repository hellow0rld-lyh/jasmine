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
    this.recoveryDelay = const Duration(seconds: 2),
    this.remoteTimeout = const Duration(seconds: 8),
  })  : _initializeLocal = initializeLocal,
        _authenticateRemote = authenticateRemote;

  final Future<void> Function() _initializeLocal;
  final Future<void> Function() _authenticateRemote;
  final Duration recoveryDelay;
  final Duration remoteTimeout;

  StartupStatus _status = StartupStatus.initializing;
  Object? _lastError;
  Future<void>? _activeRemoteAttempt;
  Timer? _recoveryTimer;
  bool _recoveryAvailable = false;
  bool _disposed = false;
  var _attemptGeneration = 0;

  StartupStatus get status => _status;
  Object? get lastError => _lastError;

  Set<StartupRecoveryAction> get recoveryActions =>
      _status == StartupStatus.recoveryRequired || _recoveryAvailable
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
      if (_disposed) return;
    } catch (error) {
      _lastError = error;
      _setStatus(StartupStatus.recoveryRequired);
      return;
    }
    await retry();
  }

  Future<void> retry() {
    if (_disposed) return Future<void>.value();
    final active = _activeRemoteAttempt;
    if (active != null) return active;

    final generation = ++_attemptGeneration;
    _lastError = null;
    _recoveryAvailable = false;
    _setStatus(StartupStatus.initializing);
    _armRecoveryTimer(generation);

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
    _recoveryTimer?.cancel();
    _recoveryAvailable = false;
    _setStatus(StartupStatus.offline);
  }

  Future<void> restart() {
    if (_disposed) return Future<void>.value();
    _attemptGeneration++;
    _activeRemoteAttempt = null;
    return retry();
  }

  Future<void> _runRemoteAttempt(int generation) async {
    try {
      await _authenticateRemote().timeout(remoteTimeout);
      if (generation != _attemptGeneration) return;
      _recoveryTimer?.cancel();
      _recoveryAvailable = false;
      _setStatus(StartupStatus.ready);
    } catch (error) {
      if (generation != _attemptGeneration) return;
      _recoveryTimer?.cancel();
      _recoveryAvailable = true;
      _lastError = error;
      _setStatus(StartupStatus.recoveryRequired);
    }
  }

  void _armRecoveryTimer(int generation) {
    _recoveryTimer?.cancel();
    _recoveryTimer = Timer(recoveryDelay, () {
      if (generation != _attemptGeneration ||
          _status != StartupStatus.initializing) {
        return;
      }
      _recoveryAvailable = true;
      notifyListeners();
    });
  }

  void _setStatus(StartupStatus value) {
    if (_disposed || _status == value) return;
    _status = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _attemptGeneration++;
    _recoveryTimer?.cancel();
    super.dispose();
  }
}
