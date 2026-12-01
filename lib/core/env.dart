/// Supabase keys, passed at build time:
///   flutter run --dart-define-from-file=env.json
/// Without them the app still works, only offline (no login, no sync).
abstract final class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  /// Where the sign-in link in the email sends the user back to (the app itself).
  /// Must also be listed in Supabase > Authentication > URL Configuration > Redirect URLs.
  static const authRedirect = 'pe.nexusdv.lumo://login-callback';

  static bool get hasSupabase => supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty;
}
