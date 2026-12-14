import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/companions.dart';
import '../district/district_theme.dart';
import '../district/motion.dart';
import '../widgets/common.dart';
import 'bond_providers.dart';
import 'character_bond_emblem.dart';
import 'character_kit.dart';

/// Pestaña «Vínculo»: el nivel con el personaje que se está viendo, cómo se
/// gana y su actividad reciente.
///
/// Los puntos salen solo de actividad educativa real (ver `BondRules`), cada
/// actividad cuenta una vez y van al acompañante activo al terminarla. El
/// vínculo es solo estético: no cambia el repaso, los corazones ni la XP.
class CharacterBondPanel extends ConsumerWidget {
  const CharacterBondPanel({
    super.key,
    required this.spec,
    required this.companions,
    required this.active,
    required this.onPick,
  });

  final CompanionSpec spec;

  /// Los tres personajes (para cambiar de uno a otro sin salir del panel).
  final List<CompanionSpec> companions;

  /// ¿Es el acompañante actual? Solo él suma puntos.
  final bool active;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final info = ref.watch(bondInfoProvider(spec.id)).value;
    final status = info?.status ?? BondStatus.fromPoints(0);
    final events = info?.events ?? const <BondEvent>[];
    final c = DistrictColors.of(context);

    final summary = _Summary(spec: spec, status: status, active: active);
    final levels = _Levels(status: status);
    const rules = _Rules();
    final history = _History(spec: spec, events: events, active: active);

    return DecoratedBox(
      decoration: characterPanelDecoration(context, border: c.gold.withValues(alpha: 0.45), bevel: 18),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in companions)
              ChoiceChip(
                key: ValueKey('vinculo-elegir-${s.id}'),
                avatar: CompanionFace(spec: s, size: 24),
                label: Text(s.name.split(' ').first),
                selected: s.id == spec.id,
                onSelected: (_) => onPick(s.id),
              ),
          ]),
          const SizedBox(height: 16),
          LayoutBuilder(builder: (context, box) {
            if (box.maxWidth >= 860) {
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  flex: 11,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    summary,
                    const SizedBox(height: 16),
                    levels,
                  ]),
                ),
                const SizedBox(width: 18),
                Expanded(
                  flex: 9,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    rules,
                    const SizedBox(height: 16),
                    history,
                  ]),
                ),
              ]);
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              summary,
              const SizedBox(height: 16),
              levels,
              const SizedBox(height: 16),
              rules,
              const SizedBox(height: 16),
              history,
            ]);
          }),
        ]),
      ),
    );
  }
}

/// Recuadro con título para las secciones del panel.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return DecoratedBox(
      decoration: characterPanelDecoration(context, border: c.gold.withValues(alpha: 0.3), bevel: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: displayFont(size: 15, color: c.gold)),
          const SizedBox(height: 10),
          child,
        ]),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.spec, required this.status, required this.active});

  final CompanionSpec spec;
  final BondStatus status;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final first = spec.name.split(' ').first;
    final next = status.next;
    return _Section(
      title: 'Vínculo con $first',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          // Al subir de nivel, la insignia nueva aparece con un acercamiento breve.
          AnimatedSwitcher(
            duration: MotionScope.duration(context, const Duration(milliseconds: 350)),
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.6, end: 1).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutBack)),
                child: child,
              ),
            ),
            child: BondEmblem(key: ValueKey('emblema-${status.level.number}'), level: status.level, size: 76),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                status.level.label,
                key: const ValueKey('vinculo-nivel'),
                style: displayFont(size: 20, color: c.text),
              ),
              const SizedBox(height: 4),
              Text(
                '${status.points} ${status.points == 1 ? 'punto' : 'puntos'}',
                key: const ValueKey('vinculo-puntos'),
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.gold),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        _ProgressBar(fraction: status.fraction),
        const SizedBox(height: 8),
        Text(
          next == null
              ? 'Nivel máximo alcanzado.'
              : 'Faltan ${status.pointsToNext} ${status.pointsToNext == 1 ? 'punto' : 'puntos'} para ${next.label}.',
          key: const ValueKey('vinculo-faltan'),
          style: TextStyle(fontSize: 13, color: c.muted),
        ),
        if (!active) ...[
          const SizedBox(height: 10),
          Text(
            'Los puntos solo los suma tu acompañante actual. Elígelo en la pestaña Academia '
            'para que el vínculo con $first crezca al estudiar.',
            key: const ValueKey('vinculo-aviso'),
            style: TextStyle(fontSize: 13, height: 1.35, color: c.text),
          ),
        ],
      ]),
    );
  }
}

/// Barra de avance (se llena con una animación corta).
class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.fraction});

  final double fraction;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final dur = MotionScope.duration(context, const Duration(milliseconds: 350));
    return Semantics(
      label: 'Avance hacia el siguiente nivel',
      value: '${(fraction * 100).round()} %',
      child: ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 12,
            child: Stack(fit: StackFit.expand, children: [
              ColoredBox(color: c.gold.withValues(alpha: 0.14), child: const SizedBox.expand()),
              TweenAnimationBuilder<double>(
                key: const ValueKey('vinculo-progreso'),
                tween: Tween<double>(begin: 0, end: fraction.clamp(0.0, 1.0)),
                duration: dur,
                curve: Curves.easeOut,
                builder: (context, v, _) => Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: v,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [characterBurgundy, c.crimson, c.gold]),
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Los cinco niveles: alcanzados, actual y por alcanzar.
class _Levels extends StatelessWidget {
  const _Levels({required this.status});

  final BondStatus status;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return _Section(
      title: 'Niveles',
      child: Column(children: [
        for (final l in BondLevel.values)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(key: ValueKey('nivel-${l.number}'), children: [
              BondEmblem(level: l, size: 40, locked: !status.reached(l)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    l.label,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: status.reached(l) ? c.text : c.muted,
                    ),
                  ),
                  Text(
                    l.threshold == 0 ? 'Punto de partida' : '${l.threshold} puntos',
                    style: TextStyle(fontSize: 12, color: c.muted),
                  ),
                ]),
              ),
              if (l == status.level)
                const CharacterPill('Actual')
              else if (status.reached(l))
                Icon(Icons.check_circle, size: 20, color: c.gold)
              else
                Icon(Icons.lock_outline, size: 18, color: c.muted),
            ]),
          ),
      ]),
    );
  }
}

/// Cómo se ganan los puntos (las mismas cifras que usa el cálculo).
class _Rules extends StatelessWidget {
  const _Rules();

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return _Section(
      title: 'Cómo se gana',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final k in BondKind.values)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(key: ValueKey('regla-${k.id}'), crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(k.label, style: TextStyle(fontWeight: FontWeight.w800, color: c.text)),
                  Text(k.description, style: TextStyle(fontSize: 12.5, height: 1.3, color: c.muted)),
                ]),
              ),
              const SizedBox(width: 10),
              Text('+${BondRules.pointsFor(k)}', style: TextStyle(fontWeight: FontWeight.w900, color: c.gold)),
            ]),
          ),
        const SizedBox(height: 6),
        Text(
          'Cada actividad cuenta una sola vez y suma al acompañante que tenías activo al terminarla. '
          'Hasta ${BondRules.studySessionsPerDay} sesiones de estudio por día. '
          'El vínculo es solo estético: no cambia el repaso, los corazones ni la experiencia.',
          style: TextStyle(fontSize: 12.5, height: 1.35, color: c.muted),
        ),
      ]),
    );
  }
}

class _History extends StatelessWidget {
  const _History({required this.spec, required this.events, required this.active});

  final CompanionSpec spec;
  final List<BondEvent> events;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final first = spec.name.split(' ').first;
    return _Section(
      title: 'Actividad reciente',
      child: events.isEmpty
          ? Text(
              active
                  ? 'Todavía no hay actividad con $first. Estudia, termina un examen o cumple una misión '
                      'y aparecerá aquí.'
                  : 'Todavía no hay actividad con $first.',
              key: const ValueKey('vinculo-vacio'),
              style: TextStyle(fontSize: 13, height: 1.35, color: c.muted),
            )
          : Column(children: [
              for (var i = 0; i < events.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(key: ValueKey('evento-$i'), children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(events[i].kind.label, style: TextStyle(fontWeight: FontWeight.w700, color: c.text)),
                        Text(
                          Fmt.dateTime(DateTime.fromMillisecondsSinceEpoch(events[i].occurredAt)),
                          style: TextStyle(fontSize: 12, color: c.muted),
                        ),
                      ]),
                    ),
                    Text('+${events[i].points}', style: TextStyle(fontWeight: FontWeight.w900, color: c.gold)),
                  ]),
                ),
            ]),
    );
  }
}
