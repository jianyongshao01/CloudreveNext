/// Application-wide constants.
class AppConstants {
  AppConstants._();

  /// HTTP connect timeout in milliseconds.
  static const int connectTimeout = 15000;

  /// HTTP receive timeout in milliseconds.
  static const int receiveTimeout = 30000;

  /// HTTP send timeout in milliseconds.
  static const int sendTimeout = 60000;

  /// Default page size for paginated API requests.
  static const int defaultPageSize = 50;

  /// Maximum local cache size in bytes (256 MB).
  static const int maxCacheSize = 256 * 1024 * 1024;
}
