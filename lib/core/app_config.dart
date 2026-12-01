abstract final class AppConfig {
  static const appName = 'EcoScan AI';
  static const appVersion = '5.0';
  static const packageName = 'br.com.ecoscan.ecoscan_mobile';
  static const webUrl = 'https://ecoscanai-66682.web.app';
  static const donationUrl = '$webUrl/donate.html';
  static const apkDownloadUrl = String.fromEnvironment(
    'ECOSCAN_APK_DOWNLOAD_URL',
    defaultValue:
        'https://github.com/Marcos-Ara/ATUAL-ECOSCANAI/releases/download/APK/app-release.apk',
  );
  static const defaultLatitude = -23.5505;
  static const defaultLongitude = -46.6333;
  static const requestTimeout = Duration(seconds: 9);

  // O catálogo, os EcoPontos e o histórico usam o Supabase depois que as
  // migrações em supabase/ forem aplicadas. O modelo continua local até haver
  // uma publicação revisada e assinada no banco.
  static const useSupabaseModel = bool.fromEnvironment(
    'ECOSCAN_USE_SUPABASE_MODEL',
    defaultValue: false,
  );
  static const useSupabaseCatalog = bool.fromEnvironment(
    'ECOSCAN_USE_SUPABASE_CATALOG',
    defaultValue: false,
  );
  static const useSupabaseEcoPoints = bool.fromEnvironment(
    'ECOSCAN_USE_SUPABASE_ECOPOINTS',
    defaultValue: false,
  );
  static const syncSupabaseHistory = bool.fromEnvironment(
    'ECOSCAN_SYNC_SUPABASE_HISTORY',
    defaultValue: true,
  );
}
