import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:jasmine/basic/log.dart';
import 'package:jasmine/basic/methods.dart';
import 'package:jasmine/basic/navigator.dart';
import 'package:jasmine/configs/Authentication.dart';
import 'package:jasmine/configs/configs.dart';
import 'package:jasmine/configs/login.dart';
import 'package:jasmine/configs/network_api_host.dart';

import '../basic/web_dav_sync.dart';
import '../configs/passed.dart';
import 'app_screen.dart';
import 'calculator_screen.dart';
import 'first_login_screen.dart';
import 'network_setting_screen.dart';
import 'startup_coordinator.dart';
import 'startup_recovery_panel.dart';
import 'unlock_browser_screen.dart';

class InitScreen extends StatefulWidget {
  const InitScreen({Key? key}) : super(key: key);

  @override
  State<StatefulWidget> createState() => _InitScreenState();
}

class _InitScreenState extends State<InitScreen> {
  String? _startupImagePath;
  String _currentLine = '';
  bool _localReady = false;
  bool _navigating = false;
  int _remoteGeneration = 0;
  late final StartupCoordinator _coordinator;

  @override
  void initState() {
    super.initState();
    _coordinator = StartupCoordinator(
      initializeLocal: _initializeLocal,
      authenticateRemote: _authenticateRemote,
    )..addListener(_onStartupChanged);
    unawaited(_coordinator.start());
  }

  @override
  void dispose() {
    _remoteGeneration++;
    _coordinator.removeListener(_onStartupChanged);
    _coordinator.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (_startupImagePath != null && _startupImagePath!.isNotEmpty)
            Image.file(File(_startupImagePath!), fit: BoxFit.contain),
          ColoredBox(
            color: Theme.of(context).scaffoldBackgroundColor.withValues(
                  alpha: _startupImagePath == null || _startupImagePath!.isEmpty
                      ? 1
                      : .82,
                ),
          ),
          Center(
            child: StartupRecoveryPanel(
              status: _coordinator.status,
              recoveryActions: _availableRecoveryActions,
              currentLine: _currentLine,
              error: _coordinator.lastError,
              message: !_localReady && _coordinator.lastError == null
                  ? '正在加载本地配置…'
                  : !_localReady
                      ? '本地初始化失败'
                      : null,
              onRetry: _retry,
              onSwitchLine: _switchLine,
              onEnterOffline: _enterOffline,
            ),
          ),
        ],
      ),
    );
  }

  Set<StartupRecoveryAction> get _availableRecoveryActions {
    if (_localReady) return _coordinator.recoveryActions;
    if (_coordinator.status == StartupStatus.recoveryRequired) {
      return const <StartupRecoveryAction>{StartupRecoveryAction.retry};
    }
    return const <StartupRecoveryAction>{};
  }

  Future<void> _initializeLocal() async {
    await methods.init();
    final startupImagePath = await methods.getStartupImagePath();
    if (mounted) setState(() => _startupImagePath = startupImagePath);
    await methods.init2();
    await initLocalConfigs(context);
    _currentLine = currentApiHostName;
    _localReady = true;
    if (mounted) setState(() {});
  }

  Future<void> _authenticateRemote() async {
    final generation = ++_remoteGeneration;
    await initRemoteConfigs(
      context,
      shouldApply: () => mounted && generation == _remoteGeneration,
    );
  }

  void _onStartupChanged() {
    if (!mounted) return;
    setState(() {});
    if (_coordinator.status == StartupStatus.ready) {
      _navigateAfterStartup(offline: false);
    } else if (_coordinator.status == StartupStatus.offline) {
      _navigateAfterStartup(offline: true);
    }
  }

  void _retry() {
    if (_localReady) {
      unawaited(_coordinator.restart());
    } else {
      unawaited(_coordinator.start());
    }
  }

  Future<void> _switchLine() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const NetworkSettingScreen(returnToCaller: true),
      ),
    );
    if (!mounted || changed != true) return;
    setState(() => _currentLine = currentApiHostName);
    unawaited(_coordinator.restart());
  }

  void _enterOffline() {
    if (_localReady) {
      _remoteGeneration++;
      _coordinator.enterOffline();
    }
  }

  void _navigateAfterStartup({required bool offline}) {
    if (_navigating || !mounted) return;
    _navigating = true;
    debugPrient("STATE : $loginStatus${offline ? ' (offline)' : ''}");
    late final Widget destination;
    if (!currentPassed()) {
      destination = Platform.isLinux
          ? const CalculatorScreen()
          : const UnlockBrowserScreen();
    } else if (currentAuthentication()) {
      destination = const AuthScreen();
    } else if (!offline && loginStatus == LoginStatus.notSet) {
      destination = firstLoginScreen;
    } else {
      destination = const AppScreen();
    }

    unawaited(Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => destination),
    ));
    if (!offline) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final syncContext = appNavigatorKey.currentContext;
        if (syncContext != null) unawaited(webDavSyncAuto(syncContext));
      });
    }
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({Key? key}) : super(key: key);

  @override
  State<StatefulWidget> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(Duration.zero, () {
      test();
    });
  }

  test() async {
    if (await verifyAuthentication(context)) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (BuildContext context) {
          return const AppScreen();
        }),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("身份验证"),
      ),
      body: Center(
        child: Container(
          padding: const EdgeInsets.all(20),
          child: MaterialButton(
            onPressed: () async {
              test();
            },
            child: const Text(
              '您在之前使用APP时开启了身份验证, 请点这段文字进行身份核查, 核查通过后将会进入APP',
            ),
          ),
        ),
      ),
    );
  }
}
