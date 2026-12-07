import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../sync/sync_controller.dart';

/// Muestra un [AsyncValue] con estados de carga y error coherentes.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({super.key, required this.value, required this.builder});

  final AsyncValue<T> value;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) {
    return value.when(
      skipLoadingOnReload: true,
      data: builder,
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, st) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.error_outline, size: 40, color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 12),
            Text('Algo salió mal', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            SelectableText('$e', textAlign: TextAlign.center),
          ]),
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 56, color: scheme.primary.withValues(alpha: 0.7)),
            const SizedBox(height: 16),
            Text(title,
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center),
            if (message != null) ...[
              const SizedBox(height: 8),
              Text(message!,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                  textAlign: TextAlign.center),
            ],
            if (action != null) ...[const SizedBox(height: 20), action!],
          ]),
        ),
      ),
    );
  }
}

/// Desplegable controlado con etiqueta (estable en todas las plataformas).
class LabeledDropdown<T> extends StatelessWidget {
  const LabeledDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          items: items,
          onChanged: onChanged,
          isExpanded: true,
        ),
      ),
    );
  }
}

/// Diálogo de confirmación. Para acciones destructivas, [typeToConfirm]
/// puede exigir escribir un texto (p. ej. «BORRAR» o el nombre del mazo).
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirmar',
  bool destructive = false,
  String? typeToConfirm,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => _ConfirmDialog(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      destructive: destructive,
      typeToConfirm: typeToConfirm,
    ),
  );
  return ok ?? false;
}

/// El diálogo es dueño de su campo de texto y lo libera al desaparecer del
/// todo (antes se liberaba al cerrarse, mientras la animación de salida aún
/// lo usaba).
class _ConfirmDialog extends StatefulWidget {
  const _ConfirmDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.destructive,
    required this.typeToConfirm,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final bool destructive;
  final String? typeToConfirm;

  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final typeToConfirm = widget.typeToConfirm;
    final canConfirm = typeToConfirm == null || _controller.text.trim() == typeToConfirm;
    return AlertDialog(
      title: Text(widget.title),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.message),
        if (typeToConfirm != null) ...[
          const SizedBox(height: 16),
          Text('Escribe "$typeToConfirm" para confirmar:'),
          const SizedBox(height: 8),
          TextField(
            controller: _controller,
            autofocus: true,
            onChanged: (_) => setState(() {}),
          ),
        ],
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
        FilledButton(
          style: widget.destructive
              ? FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError)
              : null,
          onPressed: canConfirm ? () => Navigator.pop(context, true) : null,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

void showMessage(BuildContext context, String text, {SnackBarAction? action}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), action: action));
}

/// Indicador compacto del estado de sincronización (para barras de título).
class SyncBadge extends ConsumerWidget {
  const SyncBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(syncControllerProvider);
    if (status.phase == SyncPhase.disabled) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final (icon, color) = switch (status.phase) {
      SyncPhase.syncing => (Icons.sync, scheme.primary),
      SyncPhase.idle when status.pending == 0 => (Icons.cloud_done_outlined, scheme.primary),
      SyncPhase.idle => (Icons.cloud_upload_outlined, scheme.onSurfaceVariant),
      SyncPhase.error => (Icons.cloud_off_outlined, scheme.error),
      SyncPhase.accountMismatch => (Icons.warning_amber_rounded, scheme.error),
      _ => (Icons.cloud_outlined, scheme.onSurfaceVariant),
    };
    return IconButton(
      tooltip: status.label,
      icon: status.phase == SyncPhase.syncing
          ? SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: color),
            )
          : Icon(icon, color: color),
      onPressed: status.phase == SyncPhase.signedOut
          ? null
          : () => ref.read(syncControllerProvider.notifier).syncNow(),
    );
  }
}

/// Formatos de fecha en español sin dependencias adicionales.
abstract final class Fmt {
  static const _months = [
    'ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
  ];

  static String date(DateTime d) {
    final l = d.toLocal();
    return '${l.day} ${_months[l.month - 1]} ${l.year}';
  }

  static String dateTime(DateTime d) {
    final l = d.toLocal();
    final mm = l.minute.toString().padLeft(2, '0');
    return '${date(l)}, ${l.hour}:$mm';
  }

  static String due(int dueMs, {DateTime? now}) {
    final n = now ?? DateTime.now();
    final d = DateTime.fromMillisecondsSinceEpoch(dueMs);
    final diff = d.difference(n);
    if (diff.isNegative) return 'vencida';
    if (diff.inHours < 24) return 'hoy';
    if (diff.inDays < 2) return 'mañana';
    if (diff.inDays < 30) return 'en ${diff.inDays} d';
    return date(d);
  }

  static String minutes(int ms) {
    final m = (ms / 60000).round();
    if (m < 60) return '$m min';
    return '${m ~/ 60} h ${m % 60} min';
  }

  static String percent(double? v) => v == null ? '—' : '${(v * 100).toStringAsFixed(1)} %';
}
