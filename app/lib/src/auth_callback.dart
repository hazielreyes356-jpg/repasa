/// Restos de un enlace de correo de Supabase (confirmar cuenta, recuperar
/// contraseña) que llegan a la URL de la app.
///
/// En la web, Supabase devuelve los errores en el fragmento de la URL
/// (`…/repasa/#error=access_denied&error_code=otp_expired&…`). Como la app usa
/// la estrategia de URL por hash, go_router lo recibe como la ruta
/// `/error=access_denied&error_code=otp_expired&…`, que no existe, y mostraba
/// «Page Not Found». Con PKCE los errores también pueden llegar como
/// parámetros (`/?error_code=…`).
library;

/// Aviso para la pantalla de cuenta cuando el enlace ya se usó o caducó.
const kAuthNoticeLink = 'enlace';

/// Aviso genérico cuando el enlace devolvió otro error.
const kAuthNoticeError = 'error';

/// Códigos de Supabase que significan «este enlace ya no sirve»: se usó dos
/// veces, caducó o se abrió en otro navegador distinto del que lo pidió.
const _linkCodes = {
  'otp_expired',
  'access_denied',
  'flow_state_expired',
  'flow_state_not_found',
  'bad_code_verifier',
};

const _callbackKeys = {
  'error',
  'error_code',
  'error_description',
  'access_token',
  'refresh_token',
};

/// Parámetros de un retorno de Supabase, estén en la consulta o en lo que
/// go_router tomó por ruta. Vacío si [uri] es una ruta normal de la app.
Map<String, String> authCallbackParams(Uri uri) {
  final params = <String, String>{};
  for (final e in uri.queryParameters.entries) {
    if (_callbackKeys.contains(e.key)) params[e.key] = e.value;
  }
  final path = uri.path;
  if (path.length > 1 && path.contains('=')) {
    // Se separa a mano y sin decodificar: solo importan las claves y el
    // código de error (ASCII), y así una descripción mal codificada no
    // puede lanzar una excepción.
    for (final part in path.substring(1).split('&')) {
      final i = part.indexOf('=');
      if (i <= 0) continue;
      final key = part.substring(0, i);
      if (_callbackKeys.contains(key)) params[key] = part.substring(i + 1);
    }
  }
  return params;
}

/// Adónde llevar al usuario si [uri] es el retorno de un enlace de Supabase;
/// `null` si es una ruta normal de la app.
///
/// - Error de enlace → pantalla de cuenta con un aviso claro.
/// - Sesión en el fragmento (flujo implícito) → inicio; `supabase_flutter`
///   ya la leyó al arrancar.
String? authCallbackRedirect(Uri uri) {
  final params = authCallbackParams(uri);
  if (params.isEmpty) return null;
  final code = params['error_code'] ?? params['error'];
  if (code != null && code.isNotEmpty) {
    final notice = _linkCodes.contains(code) ? kAuthNoticeLink : kAuthNoticeError;
    return Uri(path: '/cuenta', queryParameters: {'aviso': notice}).toString();
  }
  if (params.containsKey('access_token') || params.containsKey('refresh_token')) {
    return '/';
  }
  return null;
}
