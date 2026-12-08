/// Runtime Supabase connection configuration for BookNest.
abstract final class SupabaseConfig {
  /// Base HTTPS endpoint URL for the provisioned BookNest Supabase project.
  static const String url = String.fromEnvironment('SUPABASE_URL');

  /// Public client publishable API key protected by PostgreSQL Row Level Security.
  static const String publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  /// Custom deep-link callback URL registered for Supabase mobile auth flows.
  static const String authRedirectUrl = 'io.booknest.app://login-callback';

  /// Whether both `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` are provided.
  static bool get isConfigured => url.isNotEmpty && publishableKey.isNotEmpty;
}
