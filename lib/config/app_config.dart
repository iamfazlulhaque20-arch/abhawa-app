/// Secure application configuration read from `--dart-define` at build time.
/// Never hardcode real secrets in source control.
class AppConfig {
  static const String appName = 'আবহাওয়া (ABHAWA)';

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  // Default fallback: Dhaka, Bangladesh
  static const double defaultLat = 23.8103;
  static const double defaultLon = 90.4125;
  static const String defaultNameBn = 'ঢাকা';
  static const String defaultDistrict = 'ঢাকা';
  static const String defaultUpazila = 'ঢাকা সদর';

  // Kaaba coordinates for Qibla calculation
  static const double kaabaLat = 21.4225;
  static const double kaabaLon = 39.8262;
}
