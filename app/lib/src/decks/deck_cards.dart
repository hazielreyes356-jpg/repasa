import 'package:material_ui/material_ui.dart';

import '../district/components.dart';
import '../district/district_theme.dart';
import '../district/subject_art.dart';
import '../home/home_kit.dart';
import '../theme/app_theme.dart';
import 'deck_library.dart';

/// Piezas visuales de la biblioteca de mazos (fase 4A). No leen datos: todo
/// llega por parámetros.

/// Acciones de una tarjeta de mazo.
class DeckCardActions {
  const DeckCardActions({
    required this.onOpen,
    required this.onStudy,
    required this.onToggleFavorite,
    required this.menu,
    this.onLongPress,
    this.onToggleChildren,
  });

  /// Tocar la tarjeta.
  final VoidCallback onOpen;
  final VoidCallback onStudy;
  final VoidCallback onToggleFavorite;

  /// Botón «…» con las opciones del mazo.
  final Widget menu;
  final VoidCallback? onLongPress;

  /// Mostrar u ocultar sus submazos (null = no tiene).
  final VoidCallback? onToggleChildren;
}

String _cards(int n) => n == 1 ? '1 tarjeta' : '$n tarjetas';

/// Tarjeta grande de mazo (vista de cuadrícula, maqueta 1).
class DeckGridCard extends StatelessWidget {
  const DeckGridCard({
    super.key,
    required this.entry,
    required this.actions,
    required this.now,
    this.selected = false,
    this.childrenOpen = true,
  });

  final DeckEntry entry;
  final DeckCardActions actions;
  final DateTime now;
  final bool selected;
  final bool childrenOpen;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final d = e.deck;
    final kids = e.overview.node.children.length;
    return LayoutBuilder(builder: (context, box) {
      final compact = box.maxWidth < 520;
      final medal = compact ? 76.0 : (box.maxWidth * 0.26).clamp(110.0, 160.0).toDouble();
      final name = Text(
        d.name.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: displayFont(size: compact ? 19 : 24, weight: 700, color: DistrictPalette.gold, spacing: 1.4),
      );
      final description = d.description.trim().isEmpty ? e.subject.label : d.description.trim();
      final head = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        if (e.parentName != null)
          Text('${e.parentName} ›',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: DistrictPalette.muted)),
        Padding(padding: const EdgeInsets.only(right: 40), child: name),
        const SizedBox(height: 4),
        Text(
          description,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: serifFont(size: compact ? 15 : 16.5, weight: 500, color: DistrictPalette.ivory, height: 1.2),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 12, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          _Meta(icon: Icons.style_outlined, text: _cards(e.counts.total)),
          _NextChip(label: nextReviewLabel(e, now), urgent: e.pendingNow),
          if (kids > 0)
            _ChildrenToggle(count: kids, open: childrenOpen, onPressed: actions.onToggleChildren),
        ]),
      ]);
      final stats = DeckStatsRow(entry: e);
      final progress = _ProgressLine(entry: e);
      final buttons = Row(children: [
        Expanded(child: DeckStudyButton(entry: e, onPressed: actions.onStudy)),
        const SizedBox(width: 10),
        actions.menu,
      ]);

      return _Frame(
        selected: selected,
        onTap: actions.onOpen,
        onLongPress: actions.onLongPress,
        star: DeckStarButton(name: d.name, favorite: e.favorite, onPressed: actions.onToggleFavorite),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SubjectMedallion(subject: e.subject, size: medal),
            SizedBox(width: compact ? 12 : 18),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                head,
                if (!compact) ...[const SizedBox(height: 12), stats],
              ]),
            ),
          ]),
          if (compact) ...[const SizedBox(height: 12), stats],
          const SizedBox(height: 12),
          progress,
          const SizedBox(height: 12),
          buttons,
        ]),
      );
    });
  }
}

/// Fila compacta de mazo (vista de lista, maqueta 3).
class DeckListRow extends StatelessWidget {
  const DeckListRow({
    super.key,
    required this.entry,
    required this.actions,
    required this.now,
    this.selected = false,
    this.childrenOpen = true,
    this.indent = 0,
  });

  final DeckEntry entry;
  final DeckCardActions actions;
  final DateTime now;
  final bool selected;
  final bool childrenOpen;
  final double indent;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final d = e.deck;
    final c = e.counts;
    final kids = e.overview.node.children.length;
    final art = subjectArtAsset(e.subject);
    return Padding(
      padding: EdgeInsets.only(left: indent),
      child: LayoutBuilder(builder: (context, box) {
        final narrow = box.maxWidth < 560;
        final info = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(
            d.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: displayFont(size: narrow ? 16 : 19, weight: 700, color: DistrictPalette.ivory, spacing: 0.8),
          ),
          const SizedBox(height: 2),
          Text(
            [
              _cards(c.total),
              if (e.overview.rawNew > c.newCount) '${e.overview.rawNew - c.newCount} nuevas más mañana',
              if (c.suspended > 0) '${c.suspended} suspendidas',
              if (d.archived) 'archivado',
            ].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5, color: DistrictPalette.muted),
          ),
          const SizedBox(height: 6),
          _ProgressLine(entry: e, dense: true),
        ]);
        final counts = Row(mainAxisSize: MainAxisSize.min, children: [
          _MiniCount(value: c.newCount, label: 'Nuevas', color: QueueColors.of(context).newCard, icon: Icons.layers_rounded),
          _MiniCount(value: c.learning, label: 'Aprend.', color: QueueColors.of(context).learning, icon: Icons.layers_rounded),
          _MiniCount(value: c.review, label: 'Repaso', color: QueueColors.of(context).review, icon: Icons.layers_rounded),
        ]);
        return _Frame(
          selected: selected,
          onTap: actions.onOpen,
          onLongPress: actions.onLongPress,
          padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
          background: art == null
              ? null
              : Positioned(
                  right: narrow ? -30 : 150,
                  top: -20,
                  bottom: -20,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: 0.13,
                      child: Image.asset(art, fit: BoxFit.contain, excludeFromSemantics: true),
                    ),
                  ),
                ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              if (kids > 0)
                IconButton(
                  tooltip: childrenOpen ? 'Contraer' : 'Expandir',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(childrenOpen ? Icons.expand_more : Icons.chevron_right, color: DistrictPalette.muted),
                  onPressed: actions.onToggleChildren,
                )
              else
                const SizedBox(width: 8),
              SubjectMedallion(subject: e.subject, size: narrow ? 52 : 68),
              const SizedBox(width: 12),
              Expanded(child: info),
              if (!narrow) ...[const SizedBox(width: 8), counts],
              DeckStarButton(name: d.name, favorite: e.favorite, onPressed: actions.onToggleFavorite, compact: true),
              actions.menu,
            ]),
            if (narrow)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Align(alignment: Alignment.centerRight, child: counts),
              ),
          ]),
        );
      }),
    );
  }
}

/// Marco común: panel biselado que se puede tocar y mantener pulsado.
class _Frame extends StatelessWidget {
  const _Frame({
    required this.child,
    required this.selected,
    required this.onTap,
    this.onLongPress,
    this.star,
    this.background,
    this.padding = const EdgeInsets.fromLTRB(18, 18, 18, 16),
  });

  final Widget child;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final Widget? star;
  final Widget? background;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      BeveledPanel(
        padding: EdgeInsets.zero,
        borderColor: selected ? DistrictPalette.ivory : homeBronze,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: BeveledRectangleBorder(borderRadius: BorderRadius.circular(12)),
            onTap: onTap,
            onLongPress: onLongPress,
            child: ClipRect(
              child: Stack(children: [
                ?background,
                Padding(padding: padding, child: child),
              ]),
            ),
          ),
        ),
      ),
      if (selected)
        const Positioned(
          left: 10,
          top: 10,
          child: Icon(Icons.check_circle_rounded, color: DistrictPalette.gold, size: 22),
        ),
      if (star case final s?) Positioned(top: 0, right: 14, child: s),
    ]);
  }
}

/// Estrella de favorito (en la cuadrícula, como un listón colgante).
class DeckStarButton extends StatelessWidget {
  const DeckStarButton({
    super.key,
    required this.name,
    required this.favorite,
    required this.onPressed,
    this.compact = false,
  });

  final String name;
  final bool favorite;
  final VoidCallback onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final tooltip = favorite ? 'Quitar $name de favoritos' : 'Marcar $name como favorito';
    final icon = Icon(
      favorite ? Icons.star_rounded : Icons.star_border_rounded,
      color: favorite ? (compact ? DistrictPalette.gold : const Color(0xFF2A1A08)) : DistrictPalette.gold,
      size: compact ? 22 : 24,
    );
    if (compact) {
      return IconButton(
        tooltip: tooltip,
        visualDensity: VisualDensity.compact,
        isSelected: favorite,
        icon: icon,
        onPressed: onPressed,
      );
    }
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        toggled: favorite,
        label: tooltip,
        child: ExcludeSemantics(
          child: InkWell(
            onTap: onPressed,
            child: CustomPaint(
              painter: _RibbonPainter(filled: favorite),
              child: SizedBox(width: 40, height: 46, child: Align(alignment: const Alignment(0, -0.35), child: icon)),
            ),
          ),
        ),
      ),
    );
  }
}

class _RibbonPainter extends CustomPainter {
  const _RibbonPainter({required this.filled});

  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width / 2, size.height - 9)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = filled ? DistrictPalette.gold : const Color(0xFF1A1410),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = DistrictPalette.gold.withValues(alpha: 0.9),
    );
  }

  @override
  bool shouldRepaint(_RibbonPainter old) => old.filled != filled;
}

/// Nuevas · Aprendiendo · Repaso (de hoy) y recuerdo estimado.
class DeckStatsRow extends StatelessWidget {
  const DeckStatsRow({super.key, required this.entry});

  final DeckEntry entry;

  @override
  Widget build(BuildContext context) {
    final c = entry.counts;
    final q = QueueColors.of(context);
    final recall = entry.recall;
    return Semantics(
      label: 'Para hoy: ${c.newCount} nuevas, ${c.learning} en aprendizaje, ${c.review} repasos. '
          'Recuerdo estimado: ${recall == null ? 'sin datos' : '${(recall * 100).round()} %'}',
      child: ExcludeSemantics(
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: _CountTile(value: c.newCount, label: 'Nuevas', color: q.newCard)),
            const SizedBox(width: 6),
            Expanded(child: _CountTile(value: c.learning, label: 'Aprendiendo', color: q.learning)),
            const SizedBox(width: 6),
            Expanded(child: _CountTile(value: c.review, label: 'Repaso', color: q.review)),
            Container(
              width: 1,
              margin: const EdgeInsets.symmetric(horizontal: 10),
              color: DistrictPalette.gold.withValues(alpha: 0.3),
            ),
            Expanded(
              child: Tooltip(
                message: 'Recuerdo medio estimado hoy por FSRS de las tarjetas ya estudiadas.',
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.psychology_outlined, color: DistrictPalette.gold, size: 26),
                    const SizedBox(width: 6),
                    Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      const Text('Recuerdo est.', style: TextStyle(fontSize: 12, color: DistrictPalette.muted)),
                      Text(recall == null ? '—' : '${(recall * 100).round()} %',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: DistrictPalette.gold)),
                    ]),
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

class _CountTile extends StatelessWidget {
  const _CountTile({required this.value, required this.label, required this.color});

  final int value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: DistrictPalette.gold.withValues(alpha: 0.25)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.layers_rounded, size: 16, color: value == 0 ? color.withValues(alpha: 0.4) : color),
              const SizedBox(width: 4),
              Text('$value',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: value == 0 ? DistrictPalette.muted : DistrictPalette.ivory,
                  )),
            ]),
            Text(label, style: const TextStyle(fontSize: 11.5, color: DistrictPalette.muted)),
          ]),
        ),
      ),
    );
  }
}

class _MiniCount extends StatelessWidget {
  const _MiniCount({required this.value, required this.label, required this.color, required this.icon});

  final int value;
  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 62,
      margin: const EdgeInsets.only(left: 4),
      padding: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: DistrictPalette.gold.withValues(alpha: 0.22)),
      ),
      child: Semantics(
        label: '$value $label',
        child: ExcludeSemantics(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: 13, color: value == 0 ? color.withValues(alpha: 0.4) : color),
                const SizedBox(width: 3),
                Text('$value',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: value == 0 ? DistrictPalette.muted : DistrictPalette.ivory,
                    )),
              ]),
              Text(label, style: const TextStyle(fontSize: 10.5, color: DistrictPalette.muted)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _ProgressLine extends StatelessWidget {
  const _ProgressLine({required this.entry, this.dense = false});

  final DeckEntry entry;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final o = entry.overview;
    final pct = (o.progress * 100).round();
    final color = entry.deck.color == null ? DistrictPalette.gold : Color(entry.deck.color!);
    if (o.counts.total == 0) {
      return Text('Sin tarjetas todavía', style: TextStyle(fontSize: dense ? 12 : 14, color: DistrictPalette.muted));
    }
    return Tooltip(
      message: '${o.seen} de ${o.counts.total} tarjetas estudiadas al menos una vez · '
          '${o.mature} maduras (intervalo de 21 días o más)',
      child: Row(children: [
        if (!dense) ...[
          Text('$pct % estudiado', style: serifFont(size: 17, weight: 600, color: DistrictPalette.ivory)),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: AnimatedBar(
            value: o.progress,
            color: color,
            height: dense ? 5 : 8,
            semanticsLabel: 'Progreso de ${entry.deck.name}',
          ),
        ),
        if (dense) ...[
          const SizedBox(width: 8),
          Text('$pct %', style: const TextStyle(fontSize: 11.5, color: DistrictPalette.muted)),
        ],
      ]),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 20, color: DistrictPalette.gold),
      const SizedBox(width: 6),
      Text(text, style: serifFont(size: 17, weight: 600, color: DistrictPalette.ivory)),
    ]);
  }
}

class _NextChip extends StatelessWidget {
  const _NextChip({required this.label, required this.urgent});

  final String label;
  final bool urgent;

  @override
  Widget build(BuildContext context) {
    final color = urgent ? DistrictPalette.fire : DistrictPalette.gold;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(urgent ? Icons.notifications_active_outlined : Icons.event_outlined, size: 16, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, color: DistrictPalette.ivory)),
          ),
        ]),
      ),
    );
  }
}

class _ChildrenToggle extends StatelessWidget {
  const _ChildrenToggle({required this.count, required this.open, required this.onPressed});

  final int count;
  final bool open;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      style: TextButton.styleFrom(
        foregroundColor: DistrictPalette.gold,
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 6),
      ),
      onPressed: onPressed,
      icon: Icon(open ? Icons.expand_less : Icons.expand_more, size: 18),
      label: Text(count == 1 ? '1 submazo' : '$count submazos'),
    );
  }
}

/// Botón carmesí «Estudiar» (o «Seguir estudiando» si ya no hay pendientes).
class DeckStudyButton extends StatelessWidget {
  const DeckStudyButton({super.key, required this.entry, required this.onPressed});

  final DeckEntry entry;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final due = entry.counts.dueTotal > 0;
    final name = entry.deck.name;
    return Tooltip(
      message: due ? 'Estudiar $name' : 'Seguir estudiando $name',
      child: SizedBox(
        height: 46,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF8E1F2C), Color(0xFF5A0F18)],
            ),
            border: Border.all(color: DistrictPalette.gold.withValues(alpha: 0.6)),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: onPressed,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(due ? Icons.play_arrow_rounded : Icons.trending_up_rounded, color: DistrictPalette.ivory),
                    const SizedBox(width: 8),
                    Text(due ? 'Estudiar' : 'Seguir estudiando',
                        style: serifFont(size: 20, weight: 700, color: DistrictPalette.ivory, height: 1.1)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Botón «…» cuadrado con borde dorado (envuelve al menú del mazo).
class DeckMoreFrame extends StatelessWidget {
  const DeckMoreFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: DistrictPalette.gold.withValues(alpha: 0.6)),
        color: Colors.black.withValues(alpha: 0.3),
      ),
      child: SizedBox(width: 52, height: 46, child: Center(child: child)),
    );
  }
}
