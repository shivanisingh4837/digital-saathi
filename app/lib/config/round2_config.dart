class Round2Config {
  const Round2Config._();

  static const configuredApiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const messageDemoImageUrl = String.fromEnvironment('MESSAGE_DEMO_IMAGE_URL');
  static const dialerDemoImageUrl = String.fromEnvironment('DIALER_DEMO_IMAGE_URL');
  static const requestTimeout = Duration(seconds: 5);
  static const maxRetries = 1;

  static String apiBaseUrl({required bool isWeb, required Uri baseUri}) {
    if (configuredApiBaseUrl.isNotEmpty) return configuredApiBaseUrl;
    if (isWeb) return baseUri.resolve('/api').toString();
    return 'http://10.0.2.2:8000/api';
  }
}
