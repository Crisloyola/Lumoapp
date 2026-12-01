import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/env.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';

GoTrueClient get _auth => Supabase.instance.client.auth;

final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Turns Supabase auth errors into short Spanish messages.
String authMessage(Object e) {
  if (e is! AuthException)
    return 'Sin conexión. Revisa tu internet e inténtalo otra vez.';
  final m = e.message.toLowerCase();
  if (m.contains('invalid login credentials'))
    return 'Correo o contraseña incorrectos.';
  if (m.contains('email not confirmed'))
    return 'Primero confirma tu correo con el enlace que te enviamos.';
  if (m.contains('already registered') ||
      m.contains('already been registered')) {
    return 'Ese correo ya tiene una cuenta. Ingresa con tu contraseña.';
  }
  if (m.contains('password') && (m.contains('least') || m.contains('weak'))) {
    return 'La contraseña es muy débil. Usa al menos 8 caracteres.';
  }
  if (m.contains('rate') || e.statusCode == '429')
    return 'Demasiados intentos. Espera unos minutos.';
  if (m.contains('same') && m.contains('password'))
    return 'La nueva contraseña debe ser distinta a la anterior.';
  return 'Algo salió mal. Inténtalo otra vez.';
}

/// Ingresar o crear cuenta con correo y contraseña.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _business = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _register = false;
  bool _busy = false;
  bool _showPassword = false;

  /// Set after sign-up when Supabase asks to confirm the email first.
  String? _pendingEmail;

  @override
  void dispose() {
    for (final c in [_business, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) {
        showLumoSnack(context, authMessage(e), type: LumoNoticeType.error);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final email = _email.text.trim();
    final password = _password.text;

    // On success the router sees the new session and opens the app by itself.
    if (!_register) {
      await _run(
        () => _auth.signInWithPassword(email: email, password: password),
      );
      return;
    }
    await _run(() async {
      final res = await _auth.signUp(
        email: email,
        password: password,
        emailRedirectTo: Env.authRedirect,
        data: {'business_name': _business.text.trim()},
      );
      if (res.session == null) setState(() => _pendingEmail = email);
    });
  }

  Future<void> _forgotPassword() async {
    final email = _email.text.trim();
    if (!_emailPattern.hasMatch(email)) {
      showLumoSnack(
        context,
        'Escribe tu correo arriba y vuelve a tocar "¿Olvidaste tu contraseña?".',
      );
      return;
    }
    await _run(() async {
      await _auth.resetPasswordForEmail(email, redirectTo: Env.authRedirect);
      if (mounted) {
        showLumoSnack(
          context,
          'Te enviamos un correo a $email para cambiar tu contraseña.',
          type: LumoNoticeType.success,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_pendingEmail != null) {
      return _ConfirmEmail(
        email: _pendingEmail!,
        onBack: () => setState(() => _pendingEmail = null),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
            children: [
              Text(
                'Lumo',
                style: Theme.of(
                  context,
                ).textTheme.headlineMedium?.copyWith(color: LumoColors.brand),
              ),
              const SizedBox(height: 8),
              Text(
                _register ? 'Crea tu cuenta' : 'Ingresa a tu negocio',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                _register
                    ? 'Tus ventas, productos y fiados quedan respaldados y los puedes ver en otro celular.'
                    : 'Ventas, inventario y fiados, aunque no tengas internet.',
                style: const TextStyle(color: LumoColors.muted, height: 1.4),
              ),
              const SizedBox(height: 24),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Ingresar')),
                  ButtonSegment(value: true, label: Text('Crear cuenta')),
                ],
                selected: {_register},
                showSelectedIcon: false,
                onSelectionChanged: _busy
                    ? null
                    : (s) => setState(() => _register = s.first),
              ),
              const SizedBox(height: 20),
              if (_register) ...[
                TextFormField(
                  controller: _business,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nombre de tu negocio',
                    hintText: 'Bodega Rosita',
                  ),
                  validator: (v) => (v ?? '').trim().isEmpty
                      ? 'Escribe el nombre de tu negocio'
                      : null,
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(labelText: 'Correo'),
                validator: (v) => _emailPattern.hasMatch((v ?? '').trim())
                    ? null
                    : 'Escribe un correo válido',
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _password,
                obscureText: !_showPassword,
                autofillHints: [
                  _register
                      ? AutofillHints.newPassword
                      : AutofillHints.password,
                ],
                decoration: InputDecoration(
                  labelText: 'Contraseña',
                  helperText: _register ? 'Al menos 8 caracteres' : null,
                  suffixIcon: IconButton(
                    tooltip: _showPassword ? 'Ocultar' : 'Mostrar',
                    icon: Icon(
                      _showPassword ? LucideIcons.eyeOff : LucideIcons.eye,
                    ),
                    onPressed: () =>
                        setState(() => _showPassword = !_showPassword),
                  ),
                ),
                validator: (v) {
                  if ((v ?? '').isEmpty) return 'Escribe tu contraseña';
                  if (_register && v!.length < 8)
                    return 'Usa al menos 8 caracteres';
                  return null;
                },
                onFieldSubmitted: (_) => _register ? null : _submit(),
              ),
              if (_register) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _confirm,
                  obscureText: !_showPassword,
                  decoration: const InputDecoration(
                    labelText: 'Repite la contraseña',
                  ),
                  validator: (v) => v == _password.text
                      ? null
                      : 'Las contraseñas no coinciden',
                  onFieldSubmitted: (_) => _submit(),
                ),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: Text(
                  _busy
                      ? 'Un momento…'
                      : (_register ? 'Crear cuenta' : 'Ingresar'),
                ),
              ),
              if (!_register)
                TextButton(
                  onPressed: _busy ? null : _forgotPassword,
                  child: const Text('¿Olvidaste tu contraseña?'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConfirmEmail extends StatefulWidget {
  const _ConfirmEmail({required this.email, required this.onBack});
  final String email;
  final VoidCallback onBack;

  @override
  State<_ConfirmEmail> createState() => _ConfirmEmailState();
}

class _ConfirmEmailState extends State<_ConfirmEmail> {
  bool _busy = false;

  Future<void> _resend() async {
    setState(() => _busy = true);
    try {
      await _auth.resend(
        type: OtpType.signup,
        email: widget.email,
        emailRedirectTo: Env.authRedirect,
      );
      if (mounted) {
        showLumoSnack(
          context,
          'Te reenviamos el correo.',
          type: LumoNoticeType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        showLumoSnack(context, authMessage(e), type: LumoNoticeType.error);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: EmptyState(
          icon: LucideIcons.mailOpen,
          title: 'Confirma tu correo',
          text:
              'Te enviamos un enlace a ${widget.email}. Ábrelo en este celular y entrarás a Lumo. '
              'Si lo abres en otro lado, vuelve aquí e ingresa con tu contraseña.',
          action: Column(
            children: [
              FilledButton(
                onPressed: _busy ? null : _resend,
                child: const Text('Reenviar correo'),
              ),
              TextButton(
                onPressed: widget.onBack,
                child: const Text('Ya confirmé, ingresar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown after opening the "cambiar contraseña" link from the email.
class NewPasswordScreen extends StatefulWidget {
  const NewPasswordScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends State<NewPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await _auth.updateUser(UserAttributes(password: _password.text));
      if (!mounted) return;
      showLumoSnack(
        context,
        'Listo, tu contraseña cambió.',
        type: LumoNoticeType.success,
      );
      widget.onDone();
    } catch (e) {
      if (mounted) {
        showLumoSnack(context, authMessage(e), type: LumoNoticeType.error);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nueva contraseña')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              TextFormField(
                controller: _password,
                obscureText: true,
                autofocus: true,
                autofillHints: const [AutofillHints.newPassword],
                decoration: const InputDecoration(
                  labelText: 'Nueva contraseña',
                  helperText: 'Al menos 8 caracteres',
                ),
                validator: (v) =>
                    (v ?? '').length < 8 ? 'Usa al menos 8 caracteres' : null,
                onFieldSubmitted: (_) => _save(),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _busy ? null : _save,
                child: const Text('Guardar contraseña'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
