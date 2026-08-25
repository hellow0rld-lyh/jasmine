# Startup network recovery — TDD evidence

## Source

The user journey and acceptance criteria were derived during this task; no
external plan file was used.

## User journeys

- A slow or unreachable login service must not keep the client on an inert
  initialization screen indefinitely.
- After two seconds, a user can retry, switch API lines, or enter offline.
- Repeated retries do not duplicate the same active attempt, and stale results
  cannot overwrite a newer attempt.
- Startup network traffic is bounded and never falls back to clear-text HTTP.

## RED / GREEN evidence

| Guarantee | Test / command | Result | Evidence |
|---|---|---|---|
| Remote authentication is bounded and exposes recovery | `flutter test test/startup_coordinator_test.dart` | PASS | Initial RED was a compile failure because `StartupCoordinator` did not exist; GREEN covers timeout, failures, retry deduplication, stale results, local failure, and disposal. |
| Recovery controls are visible and actionable | `flutter test test/startup_recovery_panel_test.dart` | PASS | Initial RED was a compile failure because `StartupRecoveryPanel` did not exist; GREEN taps retry, switch-line, and offline entry. |
| The integrated initialization screen compiles | `flutter test` | PASS | `test/widget_test.dart` constructs `InitScreen`; the full suite completed with 10 passing tests. |
| Changed startup components exceed 80% line coverage | `flutter test --coverage` | PASS | `startup_coordinator.dart`: 56/61 (91.80%); `startup_recovery_panel.dart`: 33/35 (94.29%). |

## Static analysis

`flutter analyze` reports no compile errors after the change. It exits non-zero
because the existing repository contains 96 warnings/info diagnostics, mostly
deprecated APIs and naming rules outside this task.

## Known gaps

- Whole-project line coverage is low because the legacy application had only a
  placeholder test before this work; the 80% threshold is met for both newly
  introduced startup components.
- The public `/invoke` endpoint rejects the local Rust bridge protocol. This
  change reports that failure promptly and safely, but does not invent or
  reverse-engineer a replacement server protocol.
- Native platform builds still depend on their platform toolchains and the
  external Rust core; this run verifies Dart/Flutter tests and analysis only.

## Checkpoints

- `890db22` — RED startup coordinator reproducer
- `9d9bd74` — GREEN bounded startup coordinator
- `391b0c6` — RED early recovery-action journey
- `6728756` — GREEN early recovery actions
- `019ae92` — RED recovery-panel journey
