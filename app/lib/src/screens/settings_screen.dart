import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../input/gamepad_settings.dart';
import '../config/env.dart';
import '../config/version.dart';
import '../district/player_status.dart';
import '../state/providers.dart';
import '../survival/gamification_settings.dart';
import '../sync/account_lock.dart';
import '../sync/sync_controller.dart';
import '../theme/app_theme.dart';
import '../util/file_io.dart';
import '../widgets/common.dart';
import '../widgets/media_sync_badge.dart';
import 'package_import_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(studyPrefsProvider);
    final appearance = ref.watch(appearanceProvider);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Ajustes'),
        actions: const [PlayerStatusBar(compact: true), SizedBox(width: 12)],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    leading: const Icon(Icons.auto_awesome_rounded, size: 32),
                    title: const Text('Personalización — Tu distrito, tu historia',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: const Text('Tema, fondo, avatar, personaje, colores, corazones, música, '
                        'animaciones, dificultad y aspecto de las flashcards.'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go('/ajustes/personalizacion'),
                  ),
                ),
                Card(child: ListTile(
                  leading: const Icon(Icons.sports_esports_outlined),
                  title: const Text('Control'),
                  subtitle: const Text('Mando: estilo de los botones y asignación.'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => const GamepadSettingsScreen())),
                )),
                const _Header('Cuenta y sincronización'),
                const _AccountCard(),
                const _Header('Apariencia'),
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text('Modo claro/oscuro y color base se aplican al tema Clásico. El tema '
                      'Academia del Distrito es siempre oscuro; cámbialo en Personalización.'),
                ),
                AsyncView(value: appearance, builder: (a) => _AppearanceCard(prefs: a)),
                const _Header('Estudio y repetición espaciada (FSRS)'),
                AsyncView(value: prefs, builder: (p) => _StudyCard(prefs: p)),
                const _Header('Gamificación'),
                const GamificationSettingsCard(),
                const _Header('Datos'),
                const _DataCard(),
                const _Header('Acerca de'),
                Card(
                  child: Column(children: [
                    const ListTile(
                      leading: Icon(Icons.info_outline),
                      title: Text('Repasa $kRepasaVersion · Academia del Distrito'),
                      subtitle: Text('Programación con FSRS-6 (paquete fsrs de open-spaced-repetition, '
                          'licencia MIT). Inspirada en las funciones de Anki, sin código ni recursos de Anki.'),
                    ),
                    ListTile(
                      leading: const Icon(Icons.description_outlined),
                      title: const Text('Licencias de software'),
                      onTap: () => showLicensePage(context: context, applicationName: 'Repasa'),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
        child: Text(text,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(color: Theme.of(context).colorScheme.primary)),
      );
}

// ---------------------------------------------------------------- cuenta

class _AccountCard extends ConsumerWidget {
  const _AccountCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(syncControllerProvider);
    if (!Env.hasBackend) {
      return const Card(
        child: ListTile(
          leading: Icon(Icons.cloud_off_outlined),
          title: Text('Sincronización no configurada'),
          subtitle: Text('Tus datos se guardan solo en este dispositivo. Para sincronizar, '
              'compila la app con SUPABASE_URL y SUPABASE_PUBLISHABLE_KEY (ver README).'),
        ),
      );
    }
    final user = Supabase.instance.client.auth.currentUser;
    final ctrl = ref.read(syncControllerProvider.notifier);
    return Card(
      child: Column(children: [
        ListTile(
          leading: const Icon(Icons.account_circle_outlined),
          title: Text(user?.email ?? 'Sin sesión'),
          subtitle: Text(status.label +
              (status.lastSync == null ? '' : ' · última: ${Fmt.dateTime(status.lastSync!)}')),
          trailing: user == null
              ? FilledButton(onPressed: () => context.push('/cuenta'), child: const Text('Iniciar sesión'))
              : null,
        ),
        if (status.message != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(status.message!,
                style: TextStyle(
                    color: status.phase == SyncPhase.error || status.phase == SyncPhase.accountMismatch
                        ? Theme.of(context).colorScheme.error
                        : null)),
          ),
        if (user != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.tonalIcon(
                onPressed: status.phase == SyncPhase.syncing ? null : ctrl.syncNow,
                icon: const Icon(Icons.sync),
                label: const Text('Sincronizar ahora'),
              ),
              if (status.phase == SyncPhase.accountMismatch)
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
                  onPressed: () async {
                    final ok = await confirmDialog(
                      context,
                      title: 'Usar esta cuenta en el dispositivo',
                      message: 'Se borrarán los datos locales de la otra cuenta (siguen a salvo en su '
                          'nube si ya se sincronizaron) y se descargarán los de ${user.email}.',
                      confirmLabel: 'Borrar y descargar',
                      destructive: true,
                    );
                    if (ok) await ctrl.wipeLocalAndResync();
                  },
                  child: const Text('Resolver: usar esta cuenta'),
                ),
              OutlinedButton.icon(
                // Antes intenta sincronizar; los datos se quedan ocultos en el
                // dispositivo hasta que vuelva a entrar esta cuenta.
                onPressed: () => confirmSignOut(context, ref),
                icon: const Icon(Icons.logout),
                label: const Text('Cerrar sesión'),
              ),
            ]),
          ),
      ]),
    );
  }
}

// ---------------------------------------------------------------- apariencia

class _AppearanceCard extends ConsumerWidget {
  const _AppearanceCard({required this.prefs});
  final AppearancePreferences prefs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> save(AppearancePreferences p) =>
        ref.read(databaseProvider).settings.saveAppearance(p);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SegmentedButton<ThemePreference>(
            segments: const [
              ButtonSegment(value: ThemePreference.system, label: Text('Sistema'), icon: Icon(Icons.brightness_auto)),
              ButtonSegment(value: ThemePreference.light, label: Text('Claro'), icon: Icon(Icons.light_mode)),
              ButtonSegment(value: ThemePreference.dark, label: Text('Oscuro'), icon: Icon(Icons.dark_mode)),
            ],
            selected: {prefs.theme},
            onSelectionChanged: (v) => save(prefs.copyWith(theme: v.first)),
          ),
          const SizedBox(height: 16),
          const Text('Color principal'),
          const SizedBox(height: 8),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final c in seedPalette)
              Semantics(
                button: true,
                selected: prefs.seedColor == c,
                label: 'Color de tema',
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => save(prefs.copyWith(seedColor: c)),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Color(c),
                      shape: BoxShape.circle,
                      border: Border.all(
                        width: 3,
                        color: prefs.seedColor == c
                            ? Theme.of(context).colorScheme.onSurface
                            : Colors.transparent,
                      ),
                    ),
                    child: prefs.seedColor == c ? const Icon(Icons.check, color: Colors.white) : null,
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 16),
          Text('Tamaño del texto de las tarjetas: ${(prefs.cardTextScale * 100).round()} %'),
          Slider(
            value: prefs.cardTextScale,
            min: 0.8,
            max: 1.6,
            divisions: 8,
            label: '${(prefs.cardTextScale * 100).round()} %',
            onChanged: (v) => save(prefs.copyWith(cardTextScale: v)),
          ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- estudio

class _StudyCard extends ConsumerStatefulWidget {
  const _StudyCard({required this.prefs});
  final StudyPreferences prefs;

  @override
  ConsumerState<_StudyCard> createState() => _StudyCardState();
}

class _StudyCardState extends ConsumerState<_StudyCard> {
  late double _retention = widget.prefs.scheduler.desiredRetention;
  late final _newPerDay = TextEditingController(text: '${widget.prefs.newPerDay}');
  late final _reviewsPerDay = TextEditingController(text: '${widget.prefs.reviewsPerDay}');
  late final _learning = TextEditingController(text: _stepsText(widget.prefs.scheduler.learningSteps));
  late final _relearning = TextEditingController(text: _stepsText(widget.prefs.scheduler.relearningSteps));
  late final _maxInterval = TextEditingController(text: '${widget.prefs.scheduler.maximumIntervalDays}');
  late int _dayStart = widget.prefs.dayStartHour;
  late NewReviewOrder _order = widget.prefs.order;
  late bool _fuzz = widget.prefs.scheduler.enableFuzz;
  late bool _showIntervals = widget.prefs.showIntervals;
  List<String> _problems = [];

  @override
  void dispose() {
    for (final c in [_newPerDay, _reviewsPerDay, _learning, _relearning, _maxInterval]) {
      c.dispose();
    }
    super.dispose();
  }

  static String _stepsText(List<Duration> steps) => steps.map((d) {
        if (d.inSeconds % 3600 == 0) return '${d.inHours}h';
        if (d.inSeconds % 60 == 0) return '${d.inMinutes}m';
        return '${d.inSeconds}s';
      }).join(' ');

  static List<Duration>? _parseSteps(String text) {
    final out = <Duration>[];
    for (final part in text.trim().split(RegExp(r'[\s,]+'))) {
      if (part.isEmpty) continue;
      final m = RegExp(r'^(\d+)([smhd]?)$').firstMatch(part.toLowerCase());
      if (m == null) return null;
      final n = int.parse(m[1]!);
      out.add(switch (m[2]) {
        's' => Duration(seconds: n),
        'h' => Duration(hours: n),
        'd' => Duration(days: n),
        _ => Duration(minutes: n),
      });
    }
    return out;
  }

  Future<void> _save() async {
    final learning = _parseSteps(_learning.text);
    final relearning = _parseSteps(_relearning.text);
    if (learning == null || relearning == null) {
      setState(() => _problems = ['Escribe los pasos como "1m 10m" (s, m, h).']);
      return;
    }
    final p = widget.prefs.copyWith(
      scheduler: widget.prefs.scheduler.copyWith(
        desiredRetention: double.parse(_retention.toStringAsFixed(2)),
        learningSteps: learning,
        relearningSteps: relearning,
        maximumIntervalDays: int.tryParse(_maxInterval.text) ?? 36500,
        enableFuzz: _fuzz,
      ),
      newPerDay: int.tryParse(_newPerDay.text) ?? 20,
      reviewsPerDay: int.tryParse(_reviewsPerDay.text) ?? 200,
      dayStartHour: _dayStart,
      order: _order,
      showIntervals: _showIntervals,
    );
    final problems = p.validate();
    setState(() => _problems = problems);
    if (problems.isNotEmpty) return;
    await ref.read(databaseProvider).settings.saveStudy(p);
    if (mounted) showMessage(context, 'Preferencias de estudio guardadas');
  }

  Future<void> _replayAll() async {
    final ok = await confirmDialog(
      context,
      title: 'Reprogramar todas las tarjetas',
      message: 'Se recalculará el estado FSRS de cada tarjeta a partir de su historial con la '
          'configuración actual (retención, pasos, parámetros). El historial no cambia.',
      confirmLabel: 'Reprogramar',
    );
    if (!ok || !mounted) return;
    final db = ref.read(databaseProvider);
    final prefs = await db.settings.study();
    final progress = ValueNotifier<double>(0);
    if (!mounted) return;
    unawaited(showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('Reprogramando…'),
        content: ValueListenableBuilder<double>(
          valueListenable: progress,
          builder: (_, v, _) => LinearProgressIndicator(value: v),
        ),
      ),
    ));
    final n = await db.reviews.replayAll(
      RepasaScheduler(prefs.scheduler),
      onProgress: (done, total) => progress.value = total == 0 ? 1 : done / total,
    );
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    showMessage(context, '$n tarjetas reprogramadas');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    InputDecoration dec(String label, [String? helper]) =>
        InputDecoration(labelText: label, helperText: helper, helperMaxLines: 2);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Retención deseada: ${(_retention * 100).round()} %',
              style: Theme.of(context).textTheme.titleSmall),
          Slider(
            value: _retention,
            min: SchedulerSettings.minRetention,
            max: SchedulerSettings.maxRetention,
            divisions: 29,
            label: '${(_retention * 100).round()} %',
            onChanged: (v) => setState(() => _retention = v),
          ),
          Text(
            'Probabilidad de recordar una tarjeta cuando vence. Más alta = repasos más '
            'frecuentes. 90 % es un buen punto de partida.',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _newPerDay,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: dec('Nuevas por día'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _reviewsPerDay,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: dec('Repasos por día'),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextField(controller: _learning, decoration: dec('Pasos de aprendizaje', 'p. ej. 1m 10m')),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(controller: _relearning, decoration: dec('Pasos de reaprendizaje', 'p. ej. 10m')),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _maxInterval,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: dec('Intervalo máximo (días)'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: LabeledDropdown<int>(
                label: 'El día empieza a las',
                value: _dayStart,
                items: [
                  for (var h = 0; h < 24; h++)
                    DropdownMenuItem(value: h, child: Text('${h.toString().padLeft(2, '0')}:00')),
                ],
                onChanged: (v) => setState(() => _dayStart = v ?? 4),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          LabeledDropdown<NewReviewOrder>(
            label: 'Orden de nuevas y repasos',
            value: _order,
            items: [for (final o in NewReviewOrder.values) DropdownMenuItem(value: o, child: Text(o.label))],
            onChanged: (v) => setState(() => _order = v ?? NewReviewOrder.mixed),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Variación aleatoria de intervalos (fuzz)'),
            subtitle: const Text('Evita que tarjetas creadas juntas venzan siempre el mismo día.'),
            value: _fuzz,
            onChanged: (v) => setState(() => _fuzz = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Mostrar el próximo intervalo en los botones'),
            value: _showIntervals,
            onChanged: (v) => setState(() => _showIntervals = v),
          ),
          for (final p in _problems)
            Text(p, style: TextStyle(color: scheme.error)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.end, children: [
            OutlinedButton(onPressed: _replayAll, child: const Text('Reprogramar todo')),
            FilledButton(onPressed: _save, child: const Text('Guardar')),
          ]),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- datos

class _DataCard extends ConsumerWidget {
  const _DataCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.read(databaseProvider);
    return Card(
      child: Column(children: [
        ListTile(
          leading: const Icon(Icons.upload_file_outlined),
          title: const Text('Importar CSV'),
          subtitle: const Text('Con vista previa, validación y asignación de columnas'),
          onTap: () => context.push('/importar'),
        ),
        ListTile(
          leading: const Icon(Icons.folder_zip_outlined),
          title: const Text('Importar paquete (.zip)'),
          subtitle: const Text('Tarjetas, preguntas e imágenes que alguien compartió contigo'),
          onTap: () => context.push('/importar/paquete'),
        ),
        ListTile(
          leading: const Icon(Icons.ios_share_outlined),
          title: const Text('Exportar todo el contenido como paquete (.zip)'),
          subtitle: const Text('Para compartir: tarjetas, preguntas e imágenes, sin tu progreso'),
          onTap: () => exportContentPackage(context, ref, title: 'Repasa - contenido'),
        ),
        ListTile(
          leading: const Icon(Icons.table_view_outlined),
          title: const Text('Exportar todas las notas a CSV'),
          onTap: () async {
            final csv = await CsvExporter(db).export();
            final ok = await saveTextFile('repasa_notas.csv', csv, mime: 'text/csv');
            if (context.mounted && ok) showMessage(context, 'CSV exportado');
          },
        ),
        ListTile(
          leading: const Icon(Icons.backup_outlined),
          title: const Text('Crear copia de seguridad completa (con progreso)'),
          subtitle: const Text('Para ti: archivo .json con mazos, notas, tu progreso e historial, '
              'preferencias e imágenes. No es para compartir.'),
          onTap: () async {
            final bytes = await BackupService(db).exportBytes();
            final now = DateTime.now();
            final name = 'repasa_copia_${now.year}-${now.month.toString().padLeft(2, '0')}-'
                '${now.day.toString().padLeft(2, '0')}.json';
            final ok = await saveBytes(name, bytes, mime: 'application/json');
            if (context.mounted && ok) showMessage(context, 'Copia de seguridad guardada');
          },
        ),
        ListTile(
          leading: const Icon(Icons.restore_outlined),
          title: const Text('Restaurar copia de seguridad (con progreso)'),
          onTap: () => _restore(context, db),
        ),
        ListTile(
          leading: const Icon(Icons.photo_size_select_large_outlined),
          title: const Text('Peso máximo de una imagen al agregarla'),
          subtitle: const Text('Se reduce y comprime al guardarla; esto limita el archivo original.'),
          trailing: DropdownButton<int>(
            value: ref.watch(mediaPrefsProvider).value?.maxInputMb ?? MediaPreferences.defaultMaxInputMb,
            items: [
              for (final mb in MediaPreferences.choices)
                DropdownMenuItem(value: mb, child: Text('$mb MB')),
            ],
            onChanged: (mb) async {
              if (mb == null) return;
              await db.settings.saveMedia(MediaPreferences(maxInputMb: mb));
            },
          ),
        ),
        const MediaSyncTile(),
        ListTile(
          leading: const Icon(Icons.cleaning_services_outlined),
          title: const Text('Limpiar imágenes sin usar'),
          subtitle: const Text('También se hace sola una vez por semana. Los archivos se borran '
              'de la nube 30 días después, si nada los vuelve a usar.'),
          onTap: () async {
            final n = await db.media.collectGarbage();
            if (context.mounted) showMessage(context, '$n imágenes eliminadas');
          },
        ),
        ListTile(
          leading: Icon(Icons.delete_forever_outlined, color: Theme.of(context).colorScheme.error),
          title: Text('Borrar todos los datos de este dispositivo',
              style: TextStyle(color: Theme.of(context).colorScheme.error)),
          subtitle: const Text('No afecta a la copia en la nube.'),
          onTap: () async {
            final ok = await confirmDialog(
              context,
              title: 'Borrar datos locales',
              message: 'Se eliminarán todos los mazos, tarjetas e historial de este dispositivo. '
                  'Si usas sincronización, se volverán a descargar al sincronizar.',
              confirmLabel: 'Borrar',
              destructive: true,
              typeToConfirm: 'BORRAR',
            );
            if (ok) await db.wipeAllData();
          },
        ),
      ]),
    );
  }

  Future<void> _restore(BuildContext context, RepasaDatabase db) async {
    final file = await pickFile(extensions: ['json']);
    if (file == null || !context.mounted) return;
    final service = BackupService(db);
    Map<String, Object?> json;
    Map<String, int> counts;
    try {
      json = BackupService.decode(file.bytes);
      counts = service.inspect(json);
    } on BackupFormatException catch (e) {
      showMessage(context, e.message);
      return;
    }
    final mode = await showDialog<RestoreMode>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restaurar copia'),
        content: Text(
          'La copia contiene ${counts['decks'] ?? 0} mazos, ${counts['notes'] ?? 0} notas, '
          '${counts['cards'] ?? 0} tarjetas y ${counts['review_logs'] ?? 0} revisiones.\n\n'
          '• Combinar: añade lo que falta y actualiza lo que sea más reciente en la copia.\n'
          '• Reemplazar: deja exactamente lo que hay en la copia (también en la nube al sincronizar).',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          OutlinedButton(onPressed: () => Navigator.pop(ctx, RestoreMode.replace), child: const Text('Reemplazar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, RestoreMode.merge), child: const Text('Combinar')),
        ],
      ),
    );
    if (mode == null || !context.mounted) return;
    if (mode == RestoreMode.replace) {
      final ok = await confirmDialog(
        context,
        title: 'Reemplazar todos los datos',
        message: 'Todo lo que no esté en la copia se eliminará.',
        confirmLabel: 'Reemplazar',
        destructive: true,
        typeToConfirm: 'REEMPLAZAR',
      );
      if (!ok) return;
    }
    final report = await service.restore(json, mode: mode);
    if (context.mounted) {
      showMessage(context,
          'Restaurado: ${report.inserted} nuevos, ${report.updated} actualizados, ${report.rejected} inválidos');
    }
  }
}
