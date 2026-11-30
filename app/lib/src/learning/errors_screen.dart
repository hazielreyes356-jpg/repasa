import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/district_theme.dart';
import '../screens/study_screen.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'error_providers.dart';

/// "hoy", "ayer", "hace 5 días".
String agoLabel(int ms) {
  final then = DateTime.fromMillisecondsSinceEpoch(ms);
  final now = DateTime.now();
  final days = DateTime(now.year, now.month, now.day).difference(DateTime(then.year, then.month, then.day)).inDays;
  return switch (days) {
    <= 0 => 'hoy',
    1 => 'ayer',
    _ => 'hace $days días',
  };
}

/// Clasifica el error de una nota. Solo avisa si falla: el cambio ya se ve
/// en la etiqueta o el chip, y un aviso abajo taparía los botones de
/// respuesta o «Siguiente» durante unos segundos. Toma la base y el aviso
/// antes de esperar, así funciona aunque quien lo llama desaparezca.
Future<void> classifyError(BuildContext context, WidgetRef ref, String noteId, ErrorType? type) async {
  final db = ref.read(databaseProvider);
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    await db.errors.classify(noteId: noteId, type: type);
  } on Object catch (e) {
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('No se pudo guardar la clasificación: $e')));
  }
}

/// REGISTRO DE ERRORES: tarjetas falladas en los últimos 30 días, con su
/// tipo de error editable, recuperación guiada y práctica.
class ErrorsScreen extends ConsumerStatefulWidget {
  const ErrorsScreen({super.key});

  @override
  ConsumerState<ErrorsScreen> createState() => _ErrorsScreenState();
}

class _ErrorsScreenState extends ConsumerState<ErrorsScreen> {
  /// Filtro: null = todas; [_unclassified] = sin clasificar; o un tipo.
  Object? _filter;
  static const _unclassified = 'sin';

  bool _matches(ErrorEntry e) => switch (_filter) {
        null => true,
        _unclassified => e.type == null,
        final ErrorType t => e.type == t,
        _ => true,
      };

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final errors = ref.watch(recentErrorsProvider);
    final ask = ref.watch(askErrorReasonProvider).value ?? true;
    return Scaffold(
      appBar: AppBar(title: const Text('Registro de errores')),
      body: AsyncView(
        value: errors,
        builder: (all) {
          final counts = ErrorLogRepository.countByType(all);
          final shown = all.where(_matches).toList();
          return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: [
            Text(
              'Tarjetas que respondiste «Muy difícil» en los últimos 30 días. Clasificar por qué fallaste '
              'te ayuda a ver tus patrones: se guarda como etiqueta de la nota (por ejemplo '
              '«error::confusion»), así que viaja con tu cuenta y puedes usarla en Explorar o en un '
              'examen. Las olvidadas varias veces tienen recuperación guiada.',
              style: TextStyle(color: c.muted),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Preguntar por qué fallé'),
              subtitle: const Text('Tras responder «Muy difícil», con un toque y sin interrumpir.'),
              value: ask,
              onChanged: (v) => setAskErrorReason(ref.read(databaseProvider), v),
            ),
            const SizedBox(height: 4),
            Wrap(spacing: 6, runSpacing: 6, children: [
              ChoiceChip(
                label: Text('Todas (${all.length})'),
                selected: _filter == null,
                onSelected: (_) => setState(() => _filter = null),
              ),
              ChoiceChip(
                label: Text('Sin clasificar (${counts[null] ?? 0})'),
                selected: _filter == _unclassified,
                onSelected: (_) => setState(() => _filter = _unclassified),
              ),
              for (final t in ErrorType.values)
                ChoiceChip(
                  label: Text('${t.label} (${counts[t] ?? 0})'),
                  selected: _filter == t,
                  onSelected: (_) => setState(() => _filter = t),
                ),
            ]),
            const SizedBox(height: 12),
            if (all.isEmpty)
              const EmptyState(
                icon: Icons.verified_outlined,
                title: 'Sin errores recientes',
                message: 'En los últimos 30 días no has respondido «Muy difícil» a ninguna tarjeta.',
              )
            else ...[
              if (shown.isNotEmpty)
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.tonalIcon(
                    onPressed: () => context.push(
                      '/estudiar',
                      extra: CustomStudyRequest(
                        cardIds: [for (final e in shown.take(50)) e.cardId],
                        title: 'Práctica de errores',
                      ),
                    ),
                    icon: const Icon(Icons.fitness_center_rounded),
                    label: Text('Practicar ${shown.length > 50 ? 50 : shown.length} sin afectar a FSRS'),
                  ),
                ),
              const SizedBox(height: 8),
              for (final e in shown) _ErrorTile(entry: e),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Ninguna tarjeta con este filtro.', style: TextStyle(color: c.muted)),
                ),
            ],
          ]);
        },
      ),
    );
  }
}

class _ErrorTile extends ConsumerWidget {
  const _ErrorTile({required this.entry});

  final ErrorEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final e = entry;
    final front = Markup.toPlainText(e.front).trim();
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(front.isEmpty ? '(sin texto)' : front, maxLines: 3, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          Text(
            '${e.fails == 1 ? 'Fallada 1 vez' : 'Fallada ${e.fails} veces'} · última ${agoLabel(e.lastFailMs)} · '
            '${e.lapses == 1 ? '1 olvido' : '${e.lapses} olvidos'} en total',
            style: TextStyle(fontSize: 12.5, color: c.muted),
          ),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            // Valores de texto: un elemento con valor null no llamaría a
            // onSelected. '' = quitar la clasificación.
            PopupMenuButton<String>(
              tooltip: 'Cambiar el tipo de error',
              onSelected: (id) => classifyError(context, ref, e.noteId, ErrorType.fromId(id)),
              itemBuilder: (_) => [
                for (final t in ErrorType.values)
                  PopupMenuItem(value: t.id, child: ListTile(title: Text(t.label), subtitle: Text(t.hint))),
                if (e.type != null) ...[
                  const PopupMenuDivider(),
                  const PopupMenuItem(value: '', child: Text('Quitar clasificación')),
                ],
              ],
              child: Chip(
                avatar: Icon(Icons.label_outline, size: 16, color: e.type == null ? c.muted : c.gold),
                label: Text(e.type?.label ?? 'Sin clasificar'),
              ),
            ),
            if (e.needsRecovery)
              FilledButton.icon(
                onPressed: () => context.push('/recuperar?carta=${Uri.encodeQueryComponent(e.cardId)}'),
                icon: const Icon(Icons.healing_rounded, size: 18),
                label: const Text('Recuperación guiada'),
              )
            else
              TextButton(
                onPressed: () => context.push('/recuperar?carta=${Uri.encodeQueryComponent(e.cardId)}'),
                child: const Text('Recuperación guiada'),
              ),
            TextButton(
              onPressed: () => context.push('/nota/${Uri.encodeComponent(e.noteId)}'),
              child: const Text('Editar nota'),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// Franja «¿Por qué fallaste?» tras un «Muy difícil». No bloquea: la
/// siguiente tarjeta ya está en pantalla. Al elegir, confirma en la propia
/// franja (sin avisos que tapen los botones) y se cierra sola.
class ErrorReasonStrip extends ConsumerStatefulWidget {
  const ErrorReasonStrip({super.key, required this.noteId, required this.onDone});

  final String noteId;
  final VoidCallback onDone;

  @override
  ConsumerState<ErrorReasonStrip> createState() => _ErrorReasonStripState();
}

class _ErrorReasonStripState extends ConsumerState<ErrorReasonStrip> {
  ErrorType? _saved;
  Timer? _close;

  @override
  void dispose() {
    _close?.cancel();
    super.dispose();
  }

  void _pick(ErrorType t) {
    if (_saved != null) return;
    unawaited(classifyError(context, ref, widget.noteId, t));
    setState(() => _saved = t);
    _close = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) widget.onDone();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final saved = _saved;
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        child: saved != null
            ? Row(children: [
                Icon(Icons.check_circle_outline, size: 20, color: c.gold),
                const SizedBox(width: 8),
                Expanded(child: Text('Anotado: ${saved.label}', style: TextStyle(color: c.text))),
              ])
            : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Icon(Icons.psychology_alt_outlined, size: 20, color: c.gold),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('¿Por qué fallaste la anterior?',
                        style: TextStyle(fontWeight: FontWeight.w600, color: c.text)),
                    const SizedBox(height: 6),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final t in ErrorType.values)
                        Tooltip(
                          message: t.hint,
                          child: ActionChip(label: Text(t.label), onPressed: () => _pick(t)),
                        ),
                    ]),
                  ]),
                ),
                IconButton(tooltip: 'Omitir', onPressed: widget.onDone, icon: const Icon(Icons.close)),
              ]),
      ),
    );
  }
}
