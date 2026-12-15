class ApiConstants {
  ApiConstants._();

  // HTTPS sunucu kökü. Sağlayıcı anahtarları yalnızca sunucuda saklanır.
  static const base = String.fromEnvironment('API_BASE_URL');
  static bool get configured {
    final uri = Uri.tryParse(base);
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
  }

  static String endpoint(String path) =>
      Uri.parse(base).resolve('/$path').toString();

  static const int defaultSearchRadius = 2000;
  static const int maxSearchRadius = 25000;
}
