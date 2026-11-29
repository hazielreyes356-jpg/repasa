/// Configuración por entorno, inyectada al compilar con `--dart-define`
/// (o `--dart-define-from-file=config/dev.json`).
///
/// Nunca incluyas aquí la clave `service_role`/secreta de Supabase: solo la
/// clave publicable (antes "anon"), que es segura en el cliente porque los
/// datos están protegidos por RLS.
abstract final class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  /// URL a la que redirigen los correos de recuperación de contraseña
  /// (deep link en móvil/escritorio o la URL de la web).
  static const authRedirectUrl = String.fromEnvironment(
    'AUTH_REDIRECT_URL',
    defaultValue: 'io.repasa.app://login-callback',
  );

  /// `true` si hay backend configurado. Sin él, la app funciona igual pero
  /// solo en local (sin cuenta ni sincronización).
  static bool get hasBackend =>
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
}
