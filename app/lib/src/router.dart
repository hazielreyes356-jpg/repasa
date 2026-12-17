import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import 'auth_callback.dart';
import 'clinical/clinical_run_screen.dart';
import 'clinical/clinical_screen.dart';
import 'decks/deck_detail_screen.dart';
import 'evaluation/cases_screen.dart';
import 'evaluation/convert_cards_screen.dart';
import 'evaluation/error_archive_screen.dart';
import 'evaluation/eval_providers.dart';
import 'evaluation/evaluation_home_screen.dart';
import 'evaluation/exam_history_screen.dart';
import 'evaluation/exam_results_screen.dart';
import 'evaluation/exam_run_screen.dart';
import 'evaluation/exam_setup_screen.dart';
import 'evaluation/insights_screen.dart';
import 'evaluation/question_bank_screen.dart';
import 'evaluation/question_editor_screen.dart';
import 'evaluation/question_import_screen.dart';
import 'exams/exams_screen.dart';
import 'input/pad_scope.dart';
import 'knowledge/district_screen.dart';
import 'knowledge/map_screen.dart';
import 'learning/errors_screen.dart';
import 'learning/recovery_screen.dart';
import 'mentor/feynman_screen.dart';
import 'mentor/mentor_screen.dart';
import 'official/official_screens.dart';
import 'official/suggestion_screens.dart';
import 'stats/analysis_screen.dart';
import 'screens/auth_screen.dart';
import 'screens/browse_screen.dart';
import 'screens/companions_screen.dart';
import 'screens/decks_screen.dart';
import 'screens/home_screen.dart';
import 'screens/import_screen.dart';
import 'screens/lock_screen.dart';
import 'screens/package_import_screen.dart';
import 'screens/music_screen.dart';
import 'screens/note_editor_screen.dart';
import 'screens/personalization_screen.dart';
import 'screens/rewards_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/stats_screen.dart';
import 'screens/study_screen.dart';
import 'survival/survival_providers.dart';
import 'survival/survival_run_screen.dart';
import 'sync/account_lock.dart';
import 'survival/survival_select_screen.dart';
import 'widgets/app_shell.dart';
import 'world/camp_screen.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Rutas de la app. Las secciones principales viven en un "shell" con
/// navegación adaptable; estudio, editor, importación y cuenta se abren a
/// pantalla completa por encima.
///
/// Con [lock], si los datos del dispositivo son de una cuenta sin la sesión
/// abierta, solo se ve la pantalla de bloqueo (y la de cuenta para entrar).
GoRouter buildRouter({AccountLock? lock}) => GoRouter(
      navigatorKey: rootNavigatorKey,
      observers: [PadFocusObserver()],
      initialLocation: '/',
      refreshListenable: lock,
      // Retorno de un enlace de correo de Supabase (p. ej. «el enlace ya se
      // usó»): en vez de «página no encontrada», la pantalla de cuenta lo
      // explica.
      redirect: (_, state) =>
          authCallbackRedirect(state.uri) ??
          (lock == null ? null : lockRedirect(state.uri.path, locked: lock.locked)),
      // Por si una versión de go_router no aplicara la redirección a una
      // ruta inexistente, se repite aquí.
      errorBuilder: (_, state) {
        final target = authCallbackRedirect(state.uri);
        return target == null ? const _NotFoundScreen() : _GoTo(target);
      },
      routes: [
        StatefulShellRoute(
          builder: (context, state, shell) => AppShell(navigationShell: shell),
          navigatorContainerBuilder: shellBranchContainer,
          branches: [
            StatefulShellBranch(routes: [
              GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/mazos',
                builder: (_, _) => const DecksScreen(),
                routes: [
                  // Ficha de un mazo (fase 4B del rediseño de Mazos).
                  GoRoute(path: ':id', builder: (_, state) => DeckDetailScreen(deckId: state.pathParameters['id']!)),
                ],
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/examenes', builder: (_, _) => const ExamsScreen()),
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
            examId: state.uri.queryParameters['examen'],
            timeLimitMinutes: switch (int.tryParse(state.uri.queryParameters['minutos'] ?? '')) {
              final int m when m > 0 => m.clamp(1, 240).toInt(),
              _ => null,
            },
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
          path: '/simulador',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, _) => const ClinicalScreen(),
        ),
        GoRoute(
          path: '/simulador/caso/:id',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, state) => CaseReviewScreen(caseId: state.pathParameters['id']!),
        ),
        GoRoute(
          path: '/simulador/jugar',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, state) => ClinicalRunScreen(
            mode: ClinicalMode.fromId(state.uri.queryParameters['modo']) ?? ClinicalMode.guardia,
            caseId: state.uri.queryParameters['caso'],
          ),
        ),
        // ------------------------------------------- Centro de Evaluación
        GoRoute(
          path: '/evaluacion',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, _) => const EvaluationHomeScreen(),
        ),
        GoRoute(
          path: '/evaluacion/nuevo',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, state) {
            final extra = state.extra;
            final mode = EvalMode.fromId(state.uri.queryParameters['modo']) ?? EvalMode.custom;
            return ExamSetupScreen(
              initial: extra is EvalSetupRequest ? extra : EvalSetupRequest(config: mode.defaults),
            );
          },
        ),
        GoRoute(
          path: '/evaluacion/examen/:id',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, state) => ExamRunScreen(sessionId: state.pathParameters['id']!),
        ),
        GoRoute(
          path: '/evaluacion/resultado/:id',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, state) => ExamResultsScreen(sessionId: state.pathParameters['id']!),
        ),
        GoRoute(
          path: '/evaluacion/historial',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, _) => const ExamHistoryScreen(),
        ),
        GoRoute(
          path: '/evaluacion/informe',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, _) => const InsightsScreen(),
        ),
        GoRoute(
          path: '/evaluacion/errores',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, _) => const ErrorArchiveScreen(),
        ),
        GoRoute(
          path: '/evaluacion/archivo',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, _) => const QuestionBankScreen(),
        ),
        GoRoute(
          path: '/evaluacion/pregunta/nueva',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, state) => QuestionEditorScreen(initialCaseId: state.uri.queryParameters['caso']),
        ),
        GoRoute(
          path: '/evaluacion/pregunta/:id',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, state) => QuestionEditorScreen(questionId: state.pathParameters['id']),
        ),
        GoRoute(
          path: '/evaluacion/casos',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, _) => const QuestionCasesScreen(),
        ),
        GoRoute(
          path: '/evaluacion/caso/nuevo',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, _) => const CaseEditorScreen(),
        ),
        GoRoute(
          path: '/evaluacion/caso/:id',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, state) => CaseEditorScreen(caseId: state.pathParameters['id']),
        ),
        GoRoute(
          path: '/evaluacion/distrito',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, _) => const DistrictCasesScreen(),
        ),
        GoRoute(
          path: '/evaluacion/distrito/admin',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, _) => const OfficialAdminScreen(),
        ),
        GoRoute(
          path: '/evaluacion/distrito/sugerencias',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, _) => const MySuggestionsScreen(),
        ),
        GoRoute(
          path: '/evaluacion/distrito/admin/sugerencias',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, _) => const SuggestionInboxScreen(),
        ),
        GoRoute(
          path: '/evaluacion/distrito/admin/estadisticas',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, _) => const OfficialStatsScreen(),
        ),
        GoRoute(
          path: '/evaluacion/importar',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, _) => const QuestionImportScreen(),
        ),
        GoRoute(
          path: '/evaluacion/convertir',
          parentNavigatorKey: rootNavigatorKey,
          // Sin examen (enlace incompleto) se va al historial.
          redirect: (_, state) =>
              (state.uri.queryParameters['sesion'] ?? '').isEmpty ? '/evaluacion/historial' : null,
          builder: (_, state) => ConvertCardsScreen(
            sessionId: state.uri.queryParameters['sesion']!,
            position: int.tryParse(state.uri.queryParameters['pos'] ?? ''),
          ),
        ),
        GoRoute(
          path: '/campamento',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, _) => const CampScreen(),
        ),
        GoRoute(
          path: '/campana',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, _) => const CampaignScreen(),
        ),
        GoRoute(
          path: '/mapa',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, _) => const MapScreen(),
        ),
        GoRoute(
          path: '/mapa/:id',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, state) => DistrictScreen(districtId: state.pathParameters['id']!),
        ),
        GoRoute(
          path: '/errores',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, _) => const ErrorsScreen(),
        ),
        GoRoute(
          path: '/recuperar',
          parentNavigatorKey: rootNavigatorKey,
          // Sin tarjeta (enlace incompleto) se va al registro de errores.
          redirect: (_, state) => (state.uri.queryParameters['carta'] ?? '').isEmpty ? '/errores' : null,
          builder: (_, state) => RecoveryScreen(cardId: state.uri.queryParameters['carta']!),
        ),
        GoRoute(
          path: '/analisis',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, state) => AnalysisScreen(initialDeckId: state.uri.queryParameters['mazo']),
        ),
        GoRoute(
          path: '/mentor',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, _) => const MentorScreen(),
        ),
        GoRoute(
          path: '/mentor/feynman',
          parentNavigatorKey: rootNavigatorKey,
          // Sin tarjeta (enlace incompleto) se vuelve a la pantalla del mentor.
          redirect: (_, state) => (state.uri.queryParameters['carta'] ?? '').isEmpty ? '/mentor' : null,
          builder: (_, state) => FeynmanScreen(cardId: state.uri.queryParameters['carta']!),
        ),
        GoRoute(
          path: '/importar',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, state) => ImportScreen(initialDeckId: state.uri.queryParameters['deck']),
        ),
        GoRoute(
          path: '/importar/paquete',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, _) => const PackageImportScreen(),
        ),
        GoRoute(
          path: lockPath,
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, _) => const LockScreen(),
        ),
        GoRoute(
          path: '/cuenta',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, state) => AuthScreen(
            recovery: state.uri.queryParameters['recovery'] == '1',
            notice: state.uri.queryParameters['aviso'],
          ),
        ),
      ],
    );

/// Dirección que no corresponde a ninguna pantalla (enlace viejo o mal
/// copiado).
class _NotFoundScreen extends StatelessWidget {
  const _NotFoundScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Página no encontrada')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text(
                'Esa dirección no lleva a ninguna parte de Repasa. '
                'Tus mazos y tu progreso no se ven afectados.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.go('/'),
                child: const Text('Ir al inicio'),
              ),
            ]),
          ),
        ),
      );
}

/// Lleva a [location] en cuanto se dibuja (sin dejar esta pantalla atrás).
class _GoTo extends StatefulWidget {
  const _GoTo(this.location);

  final String location;

  @override
  State<_GoTo> createState() => _GoToState();
}

class _GoToState extends State<_GoTo> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.go(widget.location);
    });
  }

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

/// Contenedor de las secciones del menú: el mismo [IndexedStack] que usa
/// `StatefulShellRoute.indexedStack` (cada sección conserva su estado; solo la
/// activa se ve y anima), con el navegador de cada sección como límite de
/// accesibilidad (`Semantics(container: true)`), como hace go_router en
/// flutter/packages#12353. Sin ese límite, la barrera de las páginas de una
/// sección bloqueaba la accesibilidad de las demás secciones ocultas y Flutter
/// fallaba al actualizarla en el teléfono (de Progreso a Personajes).
Widget shellBranchContainer(BuildContext context, StatefulNavigationShell shell, List<Widget> children) =>
    IndexedStack(
      index: shell.currentIndex,
      children: [
        for (final (i, child) in children.indexed)
          Offstage(
            offstage: i != shell.currentIndex,
            // Las secciones ocultas siguen montadas, pero no deben recibir el
            // foco (teclado o mando).
            child: ExcludeFocus(
              excluding: i != shell.currentIndex,
              child: TickerMode(
                enabled: i == shell.currentIndex,
                child: Semantics(container: true, child: child),
              ),
            ),
          ),
      ],
    );
