class BackendConfig {
  BackendConfig._();

  /// Trusted API for checkout, cancellation, reviews and order management.
  /// Pass --dart-define=BACKEND_URL=https://your-server.example when running/building.
  static const String serverBaseUrl = String.fromEnvironment(
    'BACKEND_URL',
    defaultValue: '',
  );

  static bool get hasServer => serverBaseUrl.trim().isNotEmpty;

  static Uri endpoint(String path) {
    final base = serverBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$base$normalizedPath');
  }
}
