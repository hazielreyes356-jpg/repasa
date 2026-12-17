import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/district_providers.dart';
import '../district/subject_art.dart';
import '../game/boss_ui.dart';
import '../state/providers.dart';
import '../util/file_io.dart';
import '../widgets/common.dart';
import 'deck_dialog.dart';
import 'extra_study.dart';
import 'package_import_screen.dart';
import 'study_screen.dart';

/// Opciones del menú contextual de un mazo (compartido por Inicio y Mazos).
List<PopupMenuEntry<String>> deckMenuEntries(Deck d) => [
      const PopupMenuItem(value: 'study', child: ListTile(leading: Icon(Icons.play_arrow), title: Text('Estudiar'))),
      const PopupMenuItem(
          value: 'more', child: ListTile(leading: Icon(Icons.trending_up_rounded), title: Text('Seguir estudiando'))),
      const PopupMenuItem(value: 'custom', child: ListTile(leading: Icon(Icons.tune), title: Text('Repaso personalizado'))),
      const PopupMenuItem(value: 'survival', child: ListTile(leading: Icon(Icons.favorite), title: Text('Modo supervivencia'))),
      const PopupMenuItem(
          value: 'boss',
          child: ListTile(leading: Icon(Icons.local_fire_department_rounded), title: Text('Combate contra el jefe'))),
      const PopupMenuItem(value: 'add', child: ListTile(leading: Icon(Icons.add_card), title: Text('Añadir tarjeta'))),
      const PopupMenuItem(value: 'browse', child: ListTile(leading: Icon(Icons.search), title: Text('Ver y editar tarjetas'))),
      const PopupMenuItem(value: 'stats', child: ListTile(leading: Icon(Icons.insights), title: Text('Estadísticas'))),
      const PopupMenuDivider(),
      const PopupMenuItem(
          value: 'look', child: ListTile(leading: Icon(Icons.palette_outlined), title: Text('Icono e ilustración'))),
      const PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit), title: Text('Editar'))),
      const PopupMenuItem(value: 'sub', child: ListTile(leading: Icon(Icons.create_new_folder), title: Text('Nuevo submazo'))),
      const PopupMenuItem(value: 'dup', child: ListTile(leading: Icon(Icons.copy_all), title: Text('Duplicar'))),
      const PopupMenuItem(
          value: 'share',
          child: ListTile(leading: Icon(Icons.folder_zip_outlined), title: Text('Compartir como paquete (.zip)'))),
      const PopupMenuItem(value: 'export', child: ListTile(leading: Icon(Icons.download), title: Text('Exportar CSV'))),
      PopupMenuItem(
        value: 'archive',
        child: ListTile(
          leading: const Icon(Icons.inventory_2_outlined),
          title: Text(d.archived ? 'Desarchivar' : 'Archivar'),
        ),
      ),
      const PopupMenuDivider(),
      const PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete_outline), title: Text('Eliminar'))),
    ];

String safeFileName(String s) => s.replaceAll(RegExp(r'[^\w\-áéíóúñÁÉÍÓÚÑ ]'), '_').trim();

/// Ejecuta una opción del menú del mazo. Las acciones de datos son las de
/// siempre (con confirmación y "Deshacer" al eliminar).
Future<void> runDeckAction(BuildContext context, WidgetRef ref, DeckOverview o, String action) async {
  final db = ref.read(databaseProvider);
  final d = o.node.deck;
  switch (action) {
    case 'study':
      await context.push('/estudiar?deck=${Uri.encodeQueryComponent(d.id)}');
    case 'more':
      await showExtraStudySheet(context, ref, deckIds: [d.id]);
    case 'custom':
      await showCustomStudyDialog(context, ref, deckId: d.id);
    case 'survival':
      await context.push('/supervivencia?deck=${Uri.encodeQueryComponent(d.id)}');
    case 'boss':
      await startBossBattle(context, ref, [d.id]);
    case 'add':
      await context.push('/nota/nueva?deck=${Uri.encodeQueryComponent(d.id)}');
    case 'browse':
      context.go('/explorar?deck=${Uri.encodeQueryComponent(d.id)}');
    case 'stats':
      context.go('/estadisticas?deck=${Uri.encodeQueryComponent(d.id)}');
    case 'look':
      await showDeckLookDialog(context, ref, d);
    case 'edit':
      await showDeckDialog(context, ref, deck: d);
    case 'sub':
      await showDeckDialog(context, ref, parentId: d.id);
    case 'dup':
      final copy = await db.decks.duplicate(d.id);
      if (context.mounted) showMessage(context, 'Creado "${copy.name}"');
    case 'share':
      // Tarjetas, preguntas e imágenes del mazo y sus submazos; sin progreso.
      await exportContentPackage(context, ref, deckIds: {d.id}, title: d.name);
    case 'export':
      final tree = await db.decks.tree();
      final csv = await CsvExporter(db).export(deckIds: tree.subtreeIds(d.id));
      final saved = await saveTextFile('${safeFileName(d.name)}.csv', csv, mime: 'text/csv');
      if (context.mounted && saved) showMessage(context, 'CSV exportado');
    case 'archive':
      await db.decks.setArchived(d.id, !d.archived);
    case 'delete':
      final cards = o.counts.total;
      final ok = await confirmDialog(
        context,
        title: 'Eliminar "${d.name}"',
        message: cards == 0
            ? 'Se eliminará el mazo y sus submazos.'
            : 'Se eliminarán el mazo, sus submazos y $cards tarjetas. '
                'El historial de estudio se conserva y podrás deshacerlo ahora.',
        confirmLabel: 'Eliminar',
        destructive: true,
        typeToConfirm: cards >= 20 ? d.name : null,
      );
      if (!ok) return;
      final receipt = await db.decks.delete(d.id);
      if (context.mounted) {
        showMessage(
          context,
          'Mazo eliminado',
          action: SnackBarAction(label: 'Deshacer', onPressed: () => db.decks.restore(receipt)),
        );
      }
  }
}

/// Elegir el icono y la ilustración de un mazo (solo visual).
Future<void> showDeckLookDialog(BuildContext context, WidgetRef ref, Deck d) async {
  final db = ref.read(databaseProvider);
  final visuals = await db.settings.deckVisuals();
  final custom = visuals.subjects[d.id];
  if (!context.mounted) return;
  final choice = await showDialog<Object>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Ilustración de «${d.name}»'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            const Text('Solo cambia el aspecto: tus tarjetas y tu progreso no se tocan.'),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: SubjectMedallion(subject: DeckSubject.guess(d.name), size: 48),
              title: const Text('Automática según el nombre'),
              subtitle: Text(DeckSubject.guess(d.name).label),
              trailing: custom == null ? const Icon(Icons.check_circle) : null,
              onTap: () => Navigator.pop(ctx, 'auto'),
            ),
            const Divider(),
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (final s in DeckSubject.values)
                Tooltip(
                  message: s.label,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => Navigator.pop(ctx, s),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: custom == s ? Theme.of(ctx).colorScheme.primary : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        SubjectMedallion(subject: s, size: 60),
                        const SizedBox(height: 4),
                        SizedBox(
                          width: 72,
                          child: Text(s.label,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11)),
                        ),
                      ]),
                    ),
                  ),
                ),
            ]),
          ]),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar'))],
    ),
  );
  if (choice == null) return;
  final next = choice == 'auto'
      ? visuals.withSubject(d.id, null)
      : visuals.withSubject(d.id, choice as DeckSubject);
  await db.settings.saveDeckVisuals(next);
  ref.invalidate(deckVisualsProvider);
}
