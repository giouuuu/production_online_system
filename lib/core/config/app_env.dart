import 'package:flutter_dotenv/flutter_dotenv.dart';

final class AppEnv {
  const AppEnv._();

  static String get supabaseUrl => _read('SUPABASE_URL');

  static String get supabaseAnonKey => _read('SUPABASE_ANON_KEY');

  static String _read(String key) {
    final String value = dotenv.env[key] ?? '';

    if (value.isEmpty) {
      throw StateError(
        'Missing environment variable: $key. Copy .env.sample to .env and fill it in.',
      );
    }

    return value;
  }
}
