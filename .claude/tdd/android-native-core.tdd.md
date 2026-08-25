# Android native core integration TDD evidence

## Source and user journey

The journey was derived during this task: as an Android user, I want Jasmine
1.7.20 to route application methods through its matching Rust core so stored
values, network responses, downloads, and images use the production protocol
instead of the temporary Dart stub.

## Task report

- Replaced the local Android native inputs with the three ABI libraries from
  `jasmine-android-core-v1.7.20.zip` and verified their SHA-256 hashes before
  building.
- Added a strict decoder for the v1.7.20 native response envelope
  (`error_message`, `response_data`).
- Routed Android `_invoke` calls through `MethodChannel("methods")` method
  `invoke`; retained the Dart implementation only as the non-Android stub.
- Preserved the startup timeout and recovery UI implemented by the preceding
  startup-network-recovery task.

## RED and GREEN evidence

| Guarantee | Test or command | Result | Evidence |
|---|---|---|---|
| Empty native `response_data` becomes an empty Dart string without literal quote characters | `flutter test test/native_invoke_response_test.dart` | RED before implementation | Compile-time failure: `Method not found: decodeNativeInvokeResponse`; checkpoint `9298e96` |
| Scalar and structured response data are decoded exactly once | `flutter test test/native_invoke_response_test.dart` | PASS | 5/5 tests passed |
| Native errors become `StateError` and malformed envelopes are rejected | `flutter test test/native_invoke_response_test.dart` | PASS | Error and malformed-envelope cases passed |
| Existing startup behavior remains green | `flutter test --coverage` | PASS | 15/15 total tests passed |
| Android/Kotlin integration compiles with the selected NDK | `android/gradlew.bat app:compileDebugKotlin --stacktrace` | PASS | `BUILD SUCCESSFUL`; only dependency/deprecation warnings |
| A universal release APK contains arm32, arm64, and x86_64 Flutter and Rust libraries | `flutter build apk --release` plus ZIP inventory | PASS | APK built at 42.6 MB; all three ABI library sets present |

GREEN implementation checkpoint: `ecfe745` (`fix(android): route invokes
through native core`).

## Coverage and runtime evidence

`coverage/lcov.info` records execution for every executable line in
`decodeNativeInvokeResponse`, satisfying the 80% requirement for the newly
added decoding unit. The complete suite passed 15 tests.

The release APK installed successfully on a PLF110 and completed a cold launch.
The user then confirmed the application worked successfully. Automated UI-log
collection was stopped after that confirmation, as requested.

## Artifact and known gaps

- Artifact: `build/app/outputs/flutter-apk/app-release.apk`
- SHA-256: `459CD5336D4B7CD66101928978DDADD23E98CCB45C33F1435AED850A348503B9`
- Package/version: `opensource.jmtt2mic`, `1.7.20+48`
- Minimum/target SDK: 21/35
- The repository intentionally ignores `*.so`; the verified v1.7.20 binaries
  remain installed in this workspace but are not part of Git commits.
- The current release build uses the project's existing debug signing key. A
  distribution release still requires a dedicated release keystore.
