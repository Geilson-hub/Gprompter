/// Configuração de chaves externas.
///
/// Passe as chaves em build time:
/// ```bash
/// flutter run \
///   --dart-define=RC_ANDROID_KEY=appl_xxx \
///   --dart-define=RC_IOS_KEY=appl_xxx
/// ```
class AppConfig {
  AppConfig._();

  static const String rcAndroidApiKey = String.fromEnvironment(
    'RC_ANDROID_KEY',
    defaultValue: '',
  );

  static const String rcIosApiKey = String.fromEnvironment(
    'RC_IOS_KEY',
    defaultValue: '',
  );

  /// Entitlement configurado no dashboard RevenueCat.
  static const String proEntitlementId = 'pro';

  static bool get hasRevenueCatKey =>
      rcAndroidApiKey.isNotEmpty || rcIosApiKey.isNotEmpty;
}
