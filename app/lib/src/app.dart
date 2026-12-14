import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthChangeEvent, Supabase;

import 'characters/bond_providers.dart';
import 'config/env.dart';
import 'district/district_providers.dart';
import 'district/district_theme.dart';
import 'district/motion.dart';
import 'input/pad_focus_ring.dart';
import 'input/pad_icons.dart';
import 'input/pad_scope.dart';
import 'router.dart';
import 'state/providers.dart';
import 'sync/account_lock.dart';
import 'sync/sync_controller.dart';
import 'theme/app_theme.dart';
import 'world/world_providers.dart';

class RepasaApp extends ConsumerStatefulWidget {
  const RepasaApp({super.key});

  @override
  ConsumerState<RepasaApp> createState() => _RepasaAppState();
}

class _RepasaAppState extends ConsumerState<RepasaApp> {
  late final GoRouter _router = buildRouter(lock: ref.read(accountLockProvider));
  late final AppLifecycleListener _lifecycle;
  StreamSubscription<Object?>? _recoverySub;

  @override
  void initState() {
    super.initState();
    // Instancia el controlador de sincronización (vive toda la sesión).
    ref.read(syncControllerProvider);
    // Vínculo con el acompañante: da los puntos de lo que se estudia.
    ref.read(bondTrackerProvider);
    // Mando: navegación global y estilo de los medallones.
    PadScope.instance
      ..fallbackContext = (() => PadScope.topContextOf(rootNavigatorKey))
      ..start();
    unawaited(PadStyleSettings.instance.load());
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.read(syncControllerProvider.notifier).syncNow(),
    );
    if (Env.hasBackend) {
      // Enlace de "recuperar contraseña": abrir el formulario de nueva clave.
      _recoverySub = Supabase.instance.client.auth.onAuthStateChange.listen(
        (s) {
          if (s.event == AuthChangeEvent.passwordRecovery) {
            _router.push('/cuenta?recovery=1');
          }
        },
        // Un enlace de correo caducado o ya usado llega aquí como error. El
        // router ya lleva a la pantalla de cuenta con el aviso; no es un fallo.
        onError: (Object _) {},
      );
    }
  }

  @override
  void dispose() {
    PadScope.instance.stop();
    _recoverySub?.cancel();
    _lifecycle.dispose();
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appearance =
        ref.watch(appearanceProvider).value ?? const AppearancePreferences();
    final graphics = ref.watch(graphicsSettingsProvider).value ?? const GraphicsSettings();
    final look = ref.watch(personalizationProvider
        .select((a) => a.value ?? const PersonalizationPreferences()));
    final district = look.visualTheme == VisualTheme.district;
    final districtTheme =
        district ? buildDistrictTheme(look.accent, const [QueueColors.district]) : null;
    return MaterialApp.router(
      title: 'Repasa · Academia del Distrito',
      debugShowCheckedModeBanner: false,
      theme: districtTheme ?? buildTheme(appearance.seedColor, Brightness.light),
      darkTheme: districtTheme ?? buildTheme(appearance.seedColor, Brightness.dark),
      themeMode: district
          ? ThemeMode.dark
          : switch (appearance.theme) {
              ThemePreference.light => ThemeMode.light,
              ThemePreference.dark => ThemeMode.dark,
              ThemePreference.system => ThemeMode.system,
            },
      themeAnimationDuration: const Duration(milliseconds: 350),
      routerConfig: _router,
      locale: const Locale('es'),
      supportedLocales: const [Locale('es'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // Puente oficial temporal mientras flutter_math_fork migra a material_ui.
      // ignore: deprecated_member_use
      builder: (context, child) => MotionScope(
        level: look.motion,
        particles: look.particles,
        graphics: graphics.profile,
        child: PadFocusRing(child: MaterialUiCompatibilityBridge(child: child!)),
      ),
    );
  }
}
