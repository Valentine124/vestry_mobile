abstract final class AppConfig {
  static const environment = String.fromEnvironment(
    'VESTRY_ENV',
    defaultValue: 'development',
  );

  static const apiBaseUrlOverride = String.fromEnvironment(
    'VESTRY_API_BASE_URL',
  );

  static const developmentApiBaseUrl = String.fromEnvironment(
    'VESTRY_DEV_API_BASE_URL',
    defaultValue: 'https://vestry-api.onrender.com/api/v1',
  );

  static const productionApiBaseUrl = String.fromEnvironment(
    'VESTRY_PROD_API_BASE_URL',
    defaultValue: 'https://vestry-api.onrender.com/api/v1',
  );

  static String get apiBaseUrl {
    final override = apiBaseUrlOverride.trim();
    if (override.isNotEmpty) return override;
    return environment == 'production'
        ? productionApiBaseUrl
        : developmentApiBaseUrl;
  }
}
