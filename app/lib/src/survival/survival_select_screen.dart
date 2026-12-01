import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../game/progress_providers.dart';
import '../screens/extra_study.dart';
import '../state/providers.dart';
import 'heart_bar.dart';
import 'survival_art.dart';
import 'survival_providers.dart';

/// Pantalla cinematográfica de selección de dificultad, antes de entrar en la
/// Arena. Elegir una tarjeta guarda la preferencia al instante (se sincroniza)
/// y queda como modo activo para la partida.
class SurvivalSelectScreen extends ConsumerStatefulWidget {
  const SurvivalSelectScreen({super.key, required this.deckIds});

  /// Mazos de la partida; vacío = todos los mazos con tarjetas pendientes.
  final List<String> deckIds;

  @override
  ConsumerState<SurvivalSelectScreen> createState() => _SurvivalSelectScreenState();
}

class _SurvivalSelectScreenState extends ConsumerState<SurvivalSelectScreen> {
  final _page = PageController(viewportFraction: 0.86, initialPage: 1);
  bool _pageSynced = false;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  Future<void> _select(SurvivalDifficulty d) async {
    await ref.read(databaseProvider).survival.setDifficulty(d);
  }

  Future<void> _enter(SurvivalDifficulty d) async {
    var decks = widget.deckIds;
    final overview = await ref.read(deckOverviewProvider.future);
    if (decks.isEmpty) {
      decks = [
        for (final o in overview)
          if (o.node.depth == 0 && o.counts.dueTotal > 0) o.node.deck.id,
      ];
    } else if (!overview.any((o) => decks.contains(o.node.deck.id) && o.counts.dueTotal > 0)) {
      decks = const [];
    }
    if (!mounted) return;
    if (decks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('No hay tarjetas pendientes para entrar en la Arena hoy.'),
          action: SnackBarAction(
            label: 'Seguir estudiando',
            onPressed: () {
              if (mounted) showExtraStudySheet(context, ref, deckIds: widget.deckIds);
            },
          ),
        ),
      );
      return;
    }
    // Copia de las reglas en este instante: la partida las conservará.
    context.pushReplacement(
      '/supervivencia/partida',
      extra: SurvivalStartRequest(deckIds: decks, rules: d.rules),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prefsAsync = ref.watch(gamePrefsProvider);
    final prefs = prefsAsync.value ?? const GamePreferences();
    final profile = ref.watch(gameProfileProvider).value;
    final selected = prefs.difficulty;
    if (!_pageSynced && prefsAsync.hasValue) {
      // Mostrar primero la tarjeta del modo guardado.
      _pageSynced = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_page.hasClients) _page.jumpToPage(selected.index);
      });
    }
    final wide = MediaQuery.sizeOf(context).width >= 980;
    final cards = [
      for (final d in SurvivalDifficulty.values)
        _ModeCard(
          difficulty: d,
          selected: d == selected,
          stats: profile?.perDifficulty[d],
          onSelect: () => _select(d),
        ),
    ];
    return Theme(
      data: ThemeData(
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: ModeStyle.of(selected).accent,
          brightness: Brightness.dark,
        ),
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFF07080B),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Modo supervivencia'),
        ),
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Column(children: [
                Text('Elige tu dificultad',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                const Text(
                  'Las reglas solo cambian el juego (corazones y XP). '
                  'Tu programación de repasos FSRS es idéntica en los tres modos.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFFB9BEC7)),
                ),
                if (profile != null) ...[
                  const SizedBox(height: 12),
                  _ProfileStrip(profile: profile, progress: ref.watch(progressionProvider).value),
                ],
              ]),
            ),
            Expanded(
              child: wide
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        for (final c in cards)
                          Expanded(child: Padding(padding: const EdgeInsets.all(8), child: c)),
                      ]),
                    )
                  : PageView(
                      controller: _page,
                      children: [
                        for (final c in cards)
                          Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8), child: c),
                      ],
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: SizedBox(
                width: double.infinity,
                height: 58,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: ModeStyle.of(selected).accent,
                    foregroundColor: ModeStyle.of(selected).onAccent,
                    textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  onPressed: () => _enter(selected),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.local_fire_department),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Entrar · modo ${selected.label} (${formatHalfHearts(selected.rules.startHalfHearts)} ♥)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.difficulty,
    required this.selected,
    required this.stats,
    required this.onSelect,
  });

  final SurvivalDifficulty difficulty;
  final bool selected;
  final DifficultyStats? stats;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final style = ModeStyle.of(difficulty);
    final rules = difficulty.rules;
    final st = stats;
    return Semantics(
      selected: selected,
      button: true,
      label: 'Modo ${difficulty.label}. ${formatHalfHearts(rules.startHalfHearts)} corazones. '
          '${style.riskLabel}. ${style.rewards}',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: selected ? style.accent : const Color(0xFF2A2D35), width: selected ? 3 : 1),
          boxShadow: selected
              ? [BoxShadow(color: style.accent.withValues(alpha: 0.45), blurRadius: 28, spreadRadius: 1)]
              : const [],
          color: const Color(0xFF111319),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onSelect,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              flex: 5,
              child: Stack(fit: StackFit.expand, children: [
                SurvivalScene(difficulty: difficulty),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0xCC111319)],
                      stops: [0.55, 1.0],
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  bottom: 12,
                  right: 16,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(difficulty.label.toUpperCase(),
                        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 2)),
                    Text(style.tagline, style: const TextStyle(color: Color(0xFFDADDE3))),
                  ]),
                ),
                if (selected)
                  Positioned(
                    top: 12,
                    right: 12,
                    child: Chip(
                      avatar: const Icon(Icons.check, size: 18),
                      label: const Text('Seleccionado'),
                      backgroundColor: style.accent,
                      labelStyle: TextStyle(color: style.onAccent),
                    ),
                  ),
              ]),
            ),
            Expanded(
              flex: 6,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    HeartBar(
                      halfHearts: rules.startHalfHearts,
                      maxHalfHearts: rules.maxHalfHearts,
                      serial: 0,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text('${formatHalfHearts(rules.startHalfHearts)} corazones',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  Text(style.description, style: const TextStyle(height: 1.35)),
                  const SizedBox(height: 12),
                  _RiskMeter(level: rules.riskLevel, label: style.riskLabel, color: style.accent),
                  const SizedBox(height: 10),
                  Row(children: [
                    Icon(Icons.emoji_events_outlined, size: 18, color: style.accent),
                    const SizedBox(width: 6),
                    Expanded(child: Text(style.rewards)),
                  ]),
                  const SizedBox(height: 10),
                  _RulesTable(rules: rules),
                  if (st != null && st.runs > 0) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Victorias ${st.victories} · Derrotas ${st.defeats} · '
                      'Récord ${st.bestSurvival} respuestas',
                      style: const TextStyle(fontSize: 12, color: Color(0xFFB9BEC7)),
                    ),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: selected
                        ? FilledButton.tonalIcon(
                            onPressed: onSelect,
                            icon: const Icon(Icons.check_circle),
                            label: const Text('Modo activo'),
                          )
                        : OutlinedButton(onPressed: onSelect, child: const Text('Elegir este modo')),
                  ),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _RiskMeter extends StatelessWidget {
  const _RiskMeter({required this.level, required this.label, required this.color});
  final int level;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(children: [
        for (var i = 1; i <= 3; i++)
          Container(
            width: 26,
            height: 8,
            margin: const EdgeInsets.only(right: 4),
            decoration: BoxDecoration(
              color: i <= level ? color : const Color(0xFF2A2D35),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        const SizedBox(width: 6),
        Flexible(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
      ]);
}

/// Resumen de reglas generado a partir de los MISMOS datos que usa el motor.
class _RulesTable extends StatelessWidget {
  const _RulesTable({required this.rules});
  final SurvivalRules rules;

  String _hearts(int half) => formatHalfHearts(half);

  @override
  Widget build(BuildContext context) {
    final hard = rules.hardDamageEvery > 1
        ? '1.º gratis; −${_hearts(rules.hardDamage)} cada ${rules.hardDamageEvery}'
        : '−${_hearts(rules.hardDamage)}';
    final rows = [
      ('Bien', '+${_hearts(rules.healGood)}'),
      ('Medio', rules.healMedium == 0 ? 'Sin cambios' : '+${_hearts(rules.healMedium)}'),
      ('Difícil', hard),
      ('Muy difícil', '${rules.veryHardFreePerCard} gratis por tarjeta; luego −${_hearts(rules.veryHardDamage)}'),
    ];
    return Column(children: [
      for (final r in rows)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(children: [
            SizedBox(width: 92, child: Text(r.$1, style: const TextStyle(color: Color(0xFFB9BEC7)))),
            Expanded(child: Text('${r.$2} ♥', style: const TextStyle(fontWeight: FontWeight.w600))),
          ]),
        ),
    ]);
  }
}

class _ProfileStrip extends StatelessWidget {
  const _ProfileStrip({required this.profile, required this.progress});
  final GameProfile profile;

  /// Progreso unificado (XP de estudio, supervivencia y misiones).
  final Progression? progress;

  @override
  Widget build(BuildContext context) {
    final unlocked = profile.badges.where((b) => b.unlocked).toList();
    return Container(
      constraints: const BoxConstraints(maxWidth: 720),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF15181F),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(children: [
        Row(children: [
          CircleAvatar(radius: 18, child: Text('${progress?.level ?? 1}', style: const TextStyle(fontWeight: FontWeight.w800))),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${progress?.rankName ?? RankTable.defaultNames.first} · nivel ${progress?.level ?? 1}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress?.levelFraction ?? 0,
                  minHeight: 6,
                  semanticsLabel: 'Progreso de nivel',
                ),
              ),
            ]),
          ),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${progress?.totalXp ?? 0} XP', style: const TextStyle(fontWeight: FontWeight.w700)),
            Text('hoy +${progress?.todayXp ?? 0}', style: const TextStyle(fontSize: 12, color: Color(0xFFB9BEC7))),
          ]),
        ]),
        if (unlocked.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final b in unlocked)
              Tooltip(
                message: b.description,
                child: Chip(
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(Icons.military_tech, size: 16),
                  label: Text(b.title, style: const TextStyle(fontSize: 12)),
                ),
              ),
          ]),
        ],
      ]),
    );
  }
}
