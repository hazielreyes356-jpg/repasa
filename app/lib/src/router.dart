import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/auth_screen.dart';
import 'screens/browse_screen.dart';
import 'screens/companions_screen.dart';
import 'screens/decks_screen.dart';
import 'screens/home_screen.dart';
import 'screens/import_screen.dart';
import 'screens/music_screen.dart';
import 'screens/note_editor_screen.dart';
import 'screens/personalization_screen.dart';
import 'screens/rewards_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/stats_screen.dart';
import 'screens/study_screen.dart';
import 'survival/survival_providers.dart';
import 'survival/survival_run_screen.dart';
import 'survival/survival_select_screen.dart';
import 'widgets/app_shell.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Rutas de la app. Las secciones principales viven en un "shell" con
/// navegación adaptable; estudio, editor, importación y cuenta se abren a
/// pantalla completa por encima.
GoRouter buildRouter() => GoRouter(
      navigatorKey: rootNavigatorKey,
      initialLocation: '/',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => AppShell(navigationShell: shell),
          branches: [
            StatefulShellBranch(routes: [
              GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/mazos', builder: (_, _) => const DecksScreen()),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/explorar',
                builder: (_, state) => BrowseScreen(
                  initialDeckId: state.uri.queryParameters['deck'],
                  initialTag: state.uri.queryParameters['tag'],
                ),
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/estadisticas',
                builder: (_, state) =>
                    StatsScreen(initialDeckId: state.uri.queryParameters['deck']),
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/recompensas', builder: (_, _) => const RewardsScreen()),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/personajes', builder: (_, _) => const CompanionsScreen()),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/musica', builder: (_, _) => const MusicScreen()),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/ajustes',
                builder: (_, _) => const SettingsScreen(),
                routes: [
                  GoRoute(
                    path: 'personalizacion',
                    builder: (_, _) => const PersonalizationScreen(),
                  ),
                ],
              ),
            ]),
          ],
        ),
        GoRoute(
          path: '/estudiar',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, state) => StudyScreen(
            deckIds: state.uri.queryParametersAll['deck'] ?? const [],
            custom: state.extra is CustomStudyRequest ? state.extra! as CustomStudyRequest : null,
            extraNew: (int.tryParse(state.uri.queryParameters['nuevas'] ?? '') ?? 0).clamp(0, 1000).toInt(),
            extraReviews: (int.tryParse(state.uri.queryParameters['repasos'] ?? '') ?? 0).clamp(0, 1000).toInt(),
          ),
        ),
        GoRoute(
          path: '/supervivencia',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, state) => SurvivalSelectScreen(
            deckIds: state.uri.queryParametersAll['deck'] ?? const [],
          ),
        ),
        GoRoute(
          path: '/supervivencia/partida',
          parentNavigatorKey: rootNavigatorKey,
          // Sin datos de partida (p. ej. al recargar la web) se vuelve al selector.
          redirect: (_, state) => state.extra is SurvivalStartRequest ? null : '/supervivencia',
          builder: (_, state) => SurvivalRunScreen(request: state.extra! as SurvivalStartRequest),
        ),
        GoRoute(
          path: '/nota/nueva',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, state) => NoteEditorScreen(
            initialDeckId: state.uri.queryParameters['deck'],
          ),
        ),
        GoRoute(
          path: '/nota/:id',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, state) => NoteEditorScreen(noteId: state.pathParameters['id']),
        ),
        GoRoute(
          path: '/importar',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, state) => ImportScreen(initialDeckId: state.uri.queryParameters['deck']),
        ),
        GoRoute(
          path: '/cuenta',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, state) =>
              AuthScreen(recovery: state.uri.queryParameters['recovery'] == '1'),
        ),
      ],
    );
