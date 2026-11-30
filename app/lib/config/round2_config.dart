class Round2Config {
  const Round2Config._();

  /// Hosted backend (Google Cloud Run). Override with --dart-define=API_BASE_URL=...
  static const hostedApiBaseUrl = 'https://digital-saathi-122270262917.asia-south1.run.app/api';

  static const configuredApiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Sent as X-API-Key on every call. Pass at build/run time, never commit it:
  ///   --dart-define=API_KEY=$(cat ../.secrets/api_keys)
  static const apiKey = String.fromEnvironment('API_KEY');

  static const messageDemoImageUrl = String.fromEnvironment('MESSAGE_DEMO_IMAGE_URL');
  static const dialerDemoImageUrl = String.fromEnvironment('DIALER_DEMO_IMAGE_URL');

  /// /understand answers in ~100-300 ms; /ask may wait for the AI.
  static const requestTimeout = Duration(seconds: 8);
  static const askTimeout = Duration(seconds: 15);
  static const maxRetries = 1;

  /// Hands-free: on the home screen Saathi greets and then listens by itself (no mic tap).
  /// Turn off with --dart-define=HANDS_FREE=false.
  static const handsFree = bool.fromEnvironment('HANDS_FREE', defaultValue: true);

  static String apiBaseUrl() =>
      configuredApiBaseUrl.isNotEmpty ? configuredApiBaseUrl : hostedApiBaseUrl;
}
