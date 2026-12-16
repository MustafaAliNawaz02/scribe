/// Build-time configuration injected with `--dart-define-from-file`.
class Env {
  const Env._();

  static const String groqApiKey = String.fromEnvironment('GROQ_API_KEY');
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');
}
