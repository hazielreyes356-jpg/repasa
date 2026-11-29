import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';
import '../widgets/common.dart';

/// Inicio de sesión, registro, recuperación y cambio de contraseña.
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key, this.recovery = false});

  /// `true` al llegar desde el enlace de recuperación de contraseña.
  final bool recovery;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;
  bool _busy = false;
  bool _obscure = true;
  String? _error;
  String? _info;

  GoTrueClient get _auth => Supabase.instance.client.auth;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      await action();
    } on AuthException catch (e) {
      setState(() => _error = _translate(e.message));
    } on Object catch (e) {
      setState(() => _error = 'No se pudo conectar: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static String _translate(String msg) {
    final m = msg.toLowerCase();
    if (m.contains('invalid login')) return 'Correo o contraseña incorrectos.';
    if (m.contains('already registered')) return 'Ese correo ya tiene una cuenta.';
    if (m.contains('email not confirmed')) return 'Confirma tu correo antes de iniciar sesión.';
    if (m.contains('password should be')) return 'La contraseña es demasiado débil.';
    return msg;
  }

  Future<void> _submit() => _run(() async {
        final email = _email.text.trim();
        if (widget.recovery) {
          await _auth.updateUser(UserAttributes(password: _password.text));
          if (mounted) {
            showMessage(context, 'Contraseña actualizada');
            context.pop();
          }
          return;
        }
        if (_register) {
          final res = await _auth.signUp(
            email: email,
            password: _password.text,
            emailRedirectTo: Env.authRedirectUrl,
          );
          if (res.session == null) {
            setState(() => _info = 'Te enviamos un correo para confirmar la cuenta. '
                'Después vuelve aquí e inicia sesión.');
            return;
          }
        } else {
          await _auth.signInWithPassword(email: email, password: _password.text);
        }
        if (mounted) context.pop();
      });

  Future<void> _forgot() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _error = 'Escribe tu correo para enviarte el enlace.');
      return;
    }
    setState(() => _busy = true);
    try {
      await _auth.resetPasswordForEmail(email, redirectTo: Env.authRedirectUrl);
      setState(() => _info = 'Si el correo existe, recibirás un enlace para crear una nueva contraseña.');
    } on Object catch (e) {
      setState(() => _error = 'No se pudo enviar: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final title = widget.recovery
        ? 'Nueva contraseña'
        : (_register ? 'Crear cuenta' : 'Iniciar sesión');
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: _form,
              child: AutofillGroup(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Icon(Icons.cloud_sync_outlined, size: 56, color: scheme.primary),
                  const SizedBox(height: 12),
                  Text(
                    widget.recovery
                        ? 'Escribe tu nueva contraseña.'
                        : 'Con una cuenta, tus mazos y tu progreso se sincronizan entre '
                            'todos tus dispositivos. Puedes seguir estudiando sin conexión.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  if (!widget.recovery) ...[
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(labelText: 'Correo electrónico'),
                      validator: (v) => (v ?? '').contains('@') ? null : 'Correo no válido',
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: _password,
                    obscureText: _obscure,
                    autofillHints: [
                      _register || widget.recovery ? AutofillHints.newPassword : AutofillHints.password,
                    ],
                    decoration: InputDecoration(
                      labelText: 'Contraseña',
                      helperText: _register || widget.recovery ? 'Mínimo 8 caracteres' : null,
                      suffixIcon: IconButton(
                        tooltip: _obscure ? 'Mostrar' : 'Ocultar',
                        icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                    validator: (v) => (v ?? '').length >= 8 ? null : 'Mínimo 8 caracteres',
                    onFieldSubmitted: (_) => _submit(),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: TextStyle(color: scheme.error)),
                  ],
                  if (_info != null) ...[
                    const SizedBox(height: 12),
                    Text(_info!, style: TextStyle(color: scheme.primary)),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(title),
                  ),
                  if (!widget.recovery) ...[
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _busy ? null : () => setState(() => _register = !_register),
                      child: Text(_register ? '¿Ya tienes cuenta? Inicia sesión' : '¿No tienes cuenta? Regístrate'),
                    ),
                    if (!_register)
                      TextButton(
                        onPressed: _busy ? null : _forgot,
                        child: const Text('¿Olvidaste tu contraseña?'),
                      ),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
