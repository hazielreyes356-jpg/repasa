import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/district_providers.dart';
import '../district/district_theme.dart';
import '../district/subject_art.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'knowledge_providers.dart';

/// Ilustración de un distrito: la elegida o la del primer mazo.
DeckSubject districtSubject(DistrictEntry d, DeckTree? tree, DeckVisuals visuals) {
  final chosen = d.subject;
  if (chosen != null) return chosen;
  for (final id in d.deckIds) {
    final deck = tree?.deck(id);
    if (deck != null) return visuals.subjectFor(deck.id, deck.name);
  }
  return DeckSubject.guess(d.name);
}

/// MAPA DE LA ACADEMIA: un distrito por mazo principal (o como lo edites),
/// unidos por un camino, con su estado según tus repasos reales.
class MapScreen extends ConsumerWidget {
  const MapScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final overview = ref.watch(districtOverviewProvider);
    final map = ref.watch(districtMapProvider).value;
    final tree = ref.watch(deckTreeProvider).value;
    final visuals = ref.watch(deckVisualsProvider).value ?? const DeckVisuals();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mapa de la Academia'),
        actions: [
          IconButton(
            tooltip: 'Editar el mapa',
            icon: const Icon(Icons.edit_location_alt_outlined),
            onPressed: () => showMapEditor(context, ref),
          ),
        ],
      ),
      body: AsyncView(
        value: overview,
        builder: (list) {
          final unlinked = map == null || tree == null || !map.custom ? const <Deck>[] : map.unlinkedRoots(tree);
          return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 40), children: [
            Text(
              map?.custom ?? false
                  ? 'Tu mapa editado. Cada distrito agrupa los mazos que elegiste; toca uno para ver su árbol de '
                      'habilidades.'
                  : 'Cada mazo principal es un distrito. Toca uno para ver su árbol de habilidades. Puedes '
                      'agrupar mazos, cambiar nombres y ordenarlos con el lápiz de arriba.',
              style: TextStyle(color: c.muted),
            ),
            const SizedBox(height: 16),
            if (list.isEmpty)
              const EmptyState(
                icon: Icons.map_outlined,
                title: 'El mapa está vacío',
                message: 'Crea un mazo, o añade distritos desde el lápiz de arriba.',
              ),
            for (final (i, d) in list.indexed)
              _DistrictStop(
                overview: d,
                subject: districtSubject(d.district, tree, visuals),
                index: i,
                first: i == 0,
                last: i == list.length - 1,
              ),
            if (unlinked.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('Mazos fuera del mapa', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 4),
              Text('Estos mazos no están en ningún distrito. Siguen ahí: solo no aparecen en el mapa.',
                  style: TextStyle(color: c.muted, fontSize: 12.5)),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final deck in unlinked)
                  ActionChip(
                    avatar: const Icon(Icons.add_location_alt_outlined, size: 18),
                    label: Text(deck.name),
                    onPressed: () => addDeckAsDistrict(context, ref, deck),
                  ),
              ]),
            ],
            const SizedBox(height: 24),
            const SkillLegend(),
          ]);
        },
      ),
    );
  }
}

/// Parada del camino: la insignia del distrito alterna a izquierda y derecha.
class _DistrictStop extends StatelessWidget {
  const _DistrictStop({
    required this.overview,
    required this.subject,
    required this.index,
    required this.first,
    required this.last,
  });

  final DistrictOverview overview;
  final DeckSubject subject;
  final int index;
  final bool first;
  final bool last;

  static const _height = 132.0;
  static const _badge = 76.0;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final s = overview.stats;
    final state = s.state;
    final color = skillColor(state, c);
    final left = index.isEven;
    final d = overview.district;
    final badge = SizedBox.square(
      dimension: _badge + 12,
      child: Stack(alignment: Alignment.center, children: [
        SizedBox.square(
          dimension: _badge + 12,
          child: CircularProgressIndicator(
            value: s.total == 0 ? 0 : s.coverage,
            strokeWidth: 5,
            color: color,
            backgroundColor: c.muted.withValues(alpha: 0.2),
            semanticsLabel: 'Vistas',
          ),
        ),
        SubjectBadge(subject: subject, size: _badge - 6),
        if (state == SkillState.mastered || state == SkillState.atRisk)
          Positioned(
            right: 0,
            top: 0,
            child: CircleAvatar(
              radius: 13,
              backgroundColor: color,
              child: Icon(skillIcon(state), size: 16, color: Colors.white),
            ),
          ),
      ]),
    );
    final text = Column(
      crossAxisAlignment: left ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          d.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: left ? TextAlign.start : TextAlign.end,
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.text),
        ),
        const SizedBox(height: 4),
        SkillStateChip(state),
        const SizedBox(height: 4),
        Text(
          overview.deckIds.isEmpty ? 'Sin mazos: edítalo para elegir alguno' : skillSummary(s),
          textAlign: left ? TextAlign.start : TextAlign.end,
          style: TextStyle(fontSize: 12.5, color: c.muted),
        ),
      ],
    );
    return Semantics(
      button: true,
      label: 'Distrito ${d.name}: ${state.label}. ${skillSummary(s)}',
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push('/mapa/${Uri.encodeComponent(d.id)}'),
        child: SizedBox(
          height: _height,
          child: CustomPaint(
            painter: _RoadPainter(left: left, first: first, last: last, color: c.gold.withValues(alpha: 0.35)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: left
                    ? [badge, const SizedBox(width: 14), Expanded(child: text)]
                    : [Expanded(child: text), const SizedBox(width: 14), badge],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Camino discontinuo entre paradas: baja desde la parada anterior (al otro
/// lado) hasta esta.
class _RoadPainter extends CustomPainter {
  _RoadPainter({required this.left, required this.first, required this.last, required this.color});

  final bool left;
  final bool first;
  final bool last;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 8 + (_DistrictStop._badge + 12) / 2;
    final here = Offset(left ? inset : size.width - inset, size.height / 2);
    final other = left ? size.width - inset : inset;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final path = Path();
    if (!first) {
      // Desde arriba, en el lado de la parada anterior.
      path
        ..moveTo(math.max(inset, (here.dx + other) / 2), 0)
        ..quadraticBezierTo(here.dx, 0, here.dx, here.dy - _DistrictStop._badge / 2 - 6);
    }
    if (!last) {
      path
        ..moveTo(here.dx, here.dy + _DistrictStop._badge / 2 + 6)
        ..quadraticBezierTo(here.dx, size.height, math.max(inset, (here.dx + other) / 2), size.height);
    }
    for (final metric in path.computeMetrics()) {
      var dist = 0.0;
      while (dist < metric.length) {
        canvas.drawPath(metric.extractPath(dist, math.min(dist + 8, metric.length)), paint);
        dist += 14;
      }
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) =>
      old.left != left || old.first != first || old.last != last || old.color != color;
}

/// Convierte un mazo fuera del mapa en un distrito nuevo.
Future<void> addDeckAsDistrict(BuildContext context, WidgetRef ref, Deck deck) async {
  final db = ref.read(databaseProvider);
  try {
    final map = await db.districts.load();
    await db.districts.save(map.withEntry(DistrictEntry(id: db.districts.newId(), name: deck.name, deckIds: [deck.id])));
  } on Object catch (e) {
    if (context.mounted) showMessage(context, 'No se pudo añadir: $e');
  }
}

/// Editor del mapa: orden, nombres, mazos, quitar distritos y volver al
/// automático. Cada cambio se guarda al momento; ninguno borra mazos.
Future<void> showMapEditor(BuildContext context, WidgetRef ref) async {
  final db = ref.read(databaseProvider);
  var map = await db.districts.load();
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
      Future<void> apply(DistrictMap next) async {
        await db.districts.save(next);
        final fresh = await db.districts.load();
        setState(() => map = fresh);
      }

      return AlertDialog(
        title: const Text('Editar el mapa'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              const Text(
                'Quitar un distrito solo lo saca del mapa: sus mazos y tarjetas no cambian.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 8),
              if (map.entries.isEmpty) const Text('No hay distritos.'),
              for (final (i, e) in map.entries.indexed)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(e.name),
                  subtitle: Text(e.deckIds.length == 1 ? '1 mazo' : '${e.deckIds.length} mazos'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      tooltip: 'Subir ${e.name}',
                      icon: const Icon(Icons.arrow_upward_rounded),
                      onPressed: i == 0 ? null : () => apply(map.moved(e.id, -1)),
                    ),
                    IconButton(
                      tooltip: 'Bajar ${e.name}',
                      icon: const Icon(Icons.arrow_downward_rounded),
                      onPressed: i == map.entries.length - 1 ? null : () => apply(map.moved(e.id, 1)),
                    ),
                    IconButton(
                      tooltip: 'Editar ${e.name}',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () async {
                        await showDistrictEditor(ctx, ref, entry: e);
                        final fresh = await db.districts.load();
                        setState(() => map = fresh);
                      },
                    ),
                    IconButton(
                      tooltip: 'Quitar ${e.name} del mapa',
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () => apply(map.without(e.id)),
                    ),
                  ]),
                ),
            ]),
          ),
        ),
        actions: [
          TextButton(
            onPressed: !map.custom
                ? null
                : () async {
                    final ok = await confirmDialog(
                      ctx,
                      title: 'Volver al mapa automático',
                      message: 'El mapa volverá a tener un distrito por cada mazo principal. Se pierden los '
                          'nombres y agrupaciones que hiciste; tus mazos y tarjetas no cambian.',
                      confirmLabel: 'Volver al automático',
                    );
                    if (!ok) return;
                    await db.districts.reset();
                    final fresh = await db.districts.load();
                    setState(() => map = fresh);
                  },
            child: const Text('Volver al automático'),
          ),
          TextButton(
            onPressed: () async {
              await showDistrictEditor(ctx, ref);
              final fresh = await db.districts.load();
              setState(() => map = fresh);
            },
            child: const Text('Nuevo distrito'),
          ),
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Listo')),
        ],
      );
    }),
  );
}

/// Crear o editar un distrito: nombre, ilustración y mazos. Un mazo solo
/// puede estar en un distrito; si estaba en otro, se mueve.
Future<void> showDistrictEditor(BuildContext context, WidgetRef ref, {DistrictEntry? entry}) async {
  final db = ref.read(databaseProvider);
  final tree = await db.decks.tree();
  final map = await db.districts.load();
  if (!context.mounted) return;
  final owner = <String, String>{
    for (final e in map.entries)
      if (e.id != entry?.id)
        for (final id in e.deckIds) id: e.name,
  };
  final name = TextEditingController(text: entry?.name ?? '');
  final chosen = <String>{...?entry?.deckIds};
  DeckSubject? subject = entry?.subject;
  String? error;
  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
      return AlertDialog(
        title: Text(entry == null ? 'Nuevo distrito' : 'Editar «${entry.name}»'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: name,
                maxLength: DistrictEntry.maxName,
                autofocus: entry == null,
                decoration: const InputDecoration(labelText: 'Nombre del distrito'),
              ),
              const SizedBox(height: 4),
              LabeledDropdown<DeckSubject?>(
                label: 'Ilustración',
                value: subject,
                items: [
                  const DropdownMenuItem(value: null, child: Text('La de su primer mazo')),
                  for (final s in DeckSubject.values) DropdownMenuItem(value: s, child: Text(s.label)),
                ],
                onChanged: (v) => setState(() => subject = v),
              ),
              const SizedBox(height: 12),
              const Text('Mazos del distrito', style: TextStyle(fontWeight: FontWeight.w600)),
              for (final n in tree.flatten())
                if (!n.deck.archived)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.only(left: 12.0 * n.depth),
                    value: chosen.contains(n.deck.id),
                    onChanged: (v) => setState(() {
                      if (v ?? false) {
                        chosen.add(n.deck.id);
                      } else {
                        chosen.remove(n.deck.id);
                      }
                    }),
                    title: Text(n.deck.name),
                    subtitle: owner[n.deck.id] == null
                        ? null
                        : Text('Ahora en «${owner[n.deck.id]}»: se moverá aquí'),
                  ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(error!, style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
                ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              final problem = DistrictEntry.validateName(name.text) ??
                  (chosen.isEmpty ? 'Elige al menos un mazo.' : null);
              if (problem != null) {
                setState(() => error = problem);
                return;
              }
              Navigator.pop(ctx, true);
            },
            child: const Text('Guardar'),
          ),
        ],
      );
    }),
  );
  // El controlador no se libera aquí: el cuadro aún se está cerrando con su
  // animación y lo usaría ya liberado.
  final text = name.text.trim();
  if (saved != true) return;
  // Orden de los mazos como en el árbol.
  final ordered = [for (final n in tree.flatten()) if (chosen.contains(n.deck.id)) n.deck.id];
  final next = DistrictEntry(
    id: entry?.id ?? db.districts.newId(),
    name: text,
    deckIds: ordered,
    subject: subject,
  );
  try {
    await db.districts.save((await db.districts.load()).withEntry(next));
  } on Object catch (e) {
    if (context.mounted) showMessage(context, 'No se pudo guardar: $e');
  }
}
