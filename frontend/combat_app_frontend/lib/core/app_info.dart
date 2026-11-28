/// Shown in feedback so reports can be tied to a build. Override per build:
/// `--dart-define=APP_VERSION=0.1.3`.
const String appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '0.1.0-beta');
