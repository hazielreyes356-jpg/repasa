import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa/src/auth_callback.dart';
import 'package:repasa/src/screens/auth_screen.dart';

void main() {
  group('authCallbackRedirect', () {
    test('enlace ya usado en el fragmento (lo que go_router toma por ruta)', () {
      // Lo que llegó en la web publicada: …/repasa/#error=access_denied&…
      final uri = Uri.parse('/error=access_denied&error_code=otp_expired'
          '&error_description=Email+link+is+invalid+or+has+expired&sb=');
      expect(authCallbackRedirect(uri), '/cuenta?aviso=enlace');
    });

    test('error como parámetros de consulta (flujo PKCE)', () {
      final uri = Uri.parse('/?error=access_denied&error_code=flow_state_expired');
      expect(authCallbackRedirect(uri), '/cuenta?aviso=enlace');
    });

    test('otro error del enlace → aviso genérico', () {
      final uri = Uri.parse('/error=server_error&error_code=unexpected_failure');
      expect(authCallbackRedirect(uri), '/cuenta?aviso=error');
    });

    test('sesión en el fragmento (flujo implícito) → inicio', () {
      final uri = Uri.parse('/access_token=abc&refresh_token=def&type=signup');
      expect(authCallbackRedirect(uri), '/');
    });

    test('una descripción mal codificada no lanza excepción', () {
      final uri = Uri.parse('/error=access_denied&error_code=otp_expired'
          '&error_description=50%25+mal');
      expect(authCallbackRedirect(uri), '/cuenta?aviso=enlace');
    });

    test('las rutas normales no se tocan', () {
      for (final loc in [
        '/',
        '/mazos',
        '/cuenta',
        '/cuenta?aviso=enlace',
        '/cuenta?recovery=1',
        '/estudiar?deck=a&deck=b&nuevas=10',
        '/explorar?tag=cardio',
        '/nota/7b0e6a51-2f0c-4f0e-9a51-3c1d2e4f5a6b',
      ]) {
        expect(authCallbackRedirect(Uri.parse(loc)), isNull, reason: loc);
      }
    });
  });

  group('AuthScreen con aviso', () {
    Future<void> pumpAuth(WidgetTester tester, {String? notice}) => tester.pumpWidget(
          ProviderScope(child: MaterialApp(home: AuthScreen(notice: notice))),
        );

    testWidgets('enlace usado: lo explica y ofrece reenviar', (tester) async {
      await pumpAuth(tester, notice: kAuthNoticeLink);
      expect(find.textContaining('ya se usó o caducó'), findsOneWidget);
      expect(find.text('Reenviar correo de confirmación'), findsOneWidget);
    });

    testWidgets('otro error: mensaje genérico', (tester) async {
      await pumpAuth(tester, notice: kAuthNoticeError);
      expect(find.textContaining('No se pudo completar el enlace'), findsOneWidget);
    });

    testWidgets('sin aviso: no muestra reenviar', (tester) async {
      await pumpAuth(tester);
      expect(find.text('Reenviar correo de confirmación'), findsNothing);
      expect(find.textContaining('ya se usó'), findsNothing);
    });
  });
}
