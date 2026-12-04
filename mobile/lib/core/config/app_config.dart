class AppConfig {
  AppConfig._();

  static const String appName = 'FleetReport';

  /// Production API URL injected at build time via:
  /// flutter build apk --release --dart-define=API_BASE_URL=https://api.yourdomain.com
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://fleetreport-api.onrender.com',
  );

  /// Security policy: camera-only by default to prevent old/spoofed meter photos.
  static const bool allowGallerySelection = bool.fromEnvironment(
    'ALLOW_GALLERY_SELECTION',
    defaultValue: false,
  );
}
