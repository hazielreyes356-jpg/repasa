import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/components.dart';
import '../district/district_theme.dart';
import '../evaluation/eval_common.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'official_providers.dart';
import 'suggestion_screens.dart';

/// Texto corto de un caso: especialidad, tema, preguntas y etapas.
String officialSummary(QuestionCase data, int questions) => [
      if (data.specialty.trim().isNotEmpty) data.specialty.trim(),
      if (data.topic.trim().isNotEmpty) data.topic.trim(),
      '$questions ${questions == 1 ? 'pregunta' : 'preguntas'}',
      if (data.progressive) '${data.stages.length + 1} etapas',
    ].join(' · ');

/// Casos del Distrito: los casos clínicos oficiales que publica el
/// administrador. Cada usuario con sesión recibe una copia de solo lectura
/// en su banco y decide si aparecen en sus exámenes.
class DistrictCasesScreen extends ConsumerStatefulWidget {
  const DistrictCasesScreen({super.key});

  @override
  ConsumerState<DistrictCasesScreen> createState() => _DistrictCasesScreenState();
}

class _DistrictCasesScreenState extends ConsumerState<DistrictCasesScreen> {
  bool _refreshing = false;

  Future<void> _refresh() async {
    final source = ref.read(officialSourceProvider);
    final owner = ref.read(officialOwnerProvider)();
    if (source == null || owner == null) {
      showMessage(context, 'Inicia sesión para recibir los casos del Distrito.');
      return;
    }
    setState(() => _refreshing = true);
    try {
      final r = await refreshOfficialCatalog(ref.read(databaseProvider), source, owner, full: true);
      if (!mounted || r == null) return;
      showMessage(
        context,
        r.changed
            ? 'Nuevos: ${r.added} · actualizados: ${r.updated} · retirados: ${r.retired}'
            : 'Ya tienes la versión más reciente de los casos.',
      );
    } on Object {
      if (mounted) showMessage(context, 'No se pudieron actualizar los casos. Revisa tu conexión e inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final admin = ref.watch(isAdminProvider).value ?? false;
    final signedIn = ref.watch(officialSourceProvider) != null && ref.watch(officialOwnerProvider)() != null;
    final width = MediaQuery.sizeOf(context).width;
    final pad = width < 600 ? 12.0 : 24.0;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Casos del Distrito'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Sugerencias',
            icon: const Icon(Icons.lightbulb_outline_rounded),
            onSelected: (v) {
              switch (v) {
                case 'request':
                  unawaited(requestNewCase(context, ref));
                case 'full':
                  unawaited(sendFullCase(context, ref));
                case 'mine':
                  unawaited(context.push('/evaluacion/distrito/sugerencias'));
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'request', child: Text('Pedir un caso nuevo')),
              PopupMenuItem(value: 'full', child: Text('Enviar un caso completo')),
              PopupMenuItem(value: 'mine', child: Text('Mis sugerencias')),
            ],
          ),
          IconButton(
            tooltip: 'Actualizar',
            onPressed: _refreshing ? null : () => unawaited(_refresh()),
            icon: _refreshing
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: AsyncView(
        value: ref.watch(officialCopiesProvider),
        builder: (copies) => ListView(
          padding: EdgeInsets.fromLTRB(pad, 12, pad, 96),
          children: [
            ReadingWidth(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(
                  'Casos clínicos escritos y revisados por el administrador de Repasa. Llegan a tu banco '
                  'al sincronizar y entran en tus exámenes como cualquier caso; no se pueden editar. '
                  'En los casos por etapas, la información nueva aparece al pulsar «Continuar el caso».',
                  style: TextStyle(color: c.muted),
                ),
                if (admin) ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: () => context.push('/evaluacion/distrito/admin'),
                      icon: const Icon(Icons.admin_panel_settings_outlined),
                      label: const Text('Administrar casos oficiales'),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                if (copies.isEmpty)
                  EmptyState(
                    icon: Icons.local_library_outlined,
                    title: 'Aún no tienes casos del Distrito',
                    message: signedIn
                        ? 'Pulsa «Actualizar» para traer los casos publicados.'
                        : 'Inicia sesión para recibir los casos del Distrito.',
                  ),
                for (final x in copies)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: GlassPanel(
                      padding: EdgeInsets.zero,
                      child: ListTile(
                        leading: Icon(Icons.verified_rounded, color: x.retired ? c.muted : c.gold),
                        title: Text(x.data.title),
                        subtitle: Text(
                          x.retired
                              ? 'Retirado por el administrador · ya no aparece en tus exámenes'
                              : officialSummary(x.data, x.questionCount),
                        ),
                        trailing: x.retired
                            ? null
                            : Row(mainAxisSize: MainAxisSize.min, children: [
                                IconButton(
                                  tooltip: 'Sugerir una mejora',
                                  onPressed: () => unawaited(suggestImprovement(context, ref, x)),
                                  icon: const Icon(Icons.rate_review_outlined),
                                ),
                                Tooltip(
                                  message: x.hidden ? 'Oculto en tus exámenes' : 'Aparece en tus exámenes',
                                  child: Switch(
                                    value: !x.hidden,
                                    onChanged: (on) => unawaited(
                                      ref.read(databaseProvider).officialCases.setHidden(x.data.id, !on),
                                    ),
                                  ),
                                ),
                              ]),
                        onTap: () => context.push('/evaluacion/caso/${x.data.id}'),
                      ),
                    ),
                  ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

/// Administración del catálogo oficial (solo la cuenta administradora; el
/// servidor rechaza a cualquier otra). Los casos se escriben en el banco
/// propio, con el editor de siempre, y desde aquí se publican.
class OfficialAdminScreen extends ConsumerStatefulWidget {
  const OfficialAdminScreen({super.key});

  @override
  ConsumerState<OfficialAdminScreen> createState() => _OfficialAdminScreenState();
}

class _OfficialAdminScreenState extends ConsumerState<OfficialAdminScreen> {
  List<OfficialCase>? _cases;
  Map<String, String> _links = const {};
  Map<String, String> _localTitles = const {};
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  RepasaDatabase get _db => ref.read(databaseProvider);

  Future<void> _load() async {
    final source = ref.read(officialSourceProvider);
    if (source == null) {
      setState(() => _error = 'Inicia sesión con la cuenta administradora.');
      return;
    }
    try {
      final all = [...await source.all()];
      final links = await _db.officialCases.links();
      final titles = <String, String>{};
      for (final id in links.values) {
        final x = await _db.evaluation.caseById(id);
        if (x != null) titles[id] = x.title;
      }
      all.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
      if (!mounted) return;
      setState(() {
        _cases = all;
        _links = links;
        _localTitles = titles;
        _error = null;
      });
    } on Object {
      if (mounted) setState(() => _error = 'No se pudo leer el catálogo. Revisa tu conexión.');
    }
  }

  /// Caso oficial que ya se publica desde [localId] (si lo hay).
  OfficialCase? _publishedFrom(String localId) {
    for (final e in _links.entries) {
      if (e.value == localId) {
        for (final oc in _cases ?? const <OfficialCase>[]) {
          if (oc.id == e.key) return oc;
        }
      }
    }
    return null;
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on QuestionValidationException catch (e) {
      if (mounted) await _showProblems(e.problems);
    } on Object {
      if (mounted) showMessage(context, 'No se pudo completar. Revisa tu conexión e inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    await _load();
  }

  Future<void> _showProblems(List<String> problems) => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Falta algo para publicar'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final p in problems)
                  Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('• $p')),
              ]),
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Entendido'))],
        ),
      );

  /// Elige un caso del banco y lo publica (nuevo o como versión nueva).
  Future<void> _pickAndPublish() async {
    final local = [
      for (final x in await _db.evaluation.cases())
        if (!x.isOfficial) x,
    ];
    if (!mounted) return;
    if (local.isEmpty) {
      showMessage(context, 'Primero escribe el caso en «Casos clínicos» con sus preguntas.');
      return;
    }
    final chosen = await showDialog<QuestionCase>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('¿Qué caso de tu banco publicas?'),
        children: [
          for (final x in local)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, x),
              child: Text(
                _publishedFrom(x.id) == null ? x.title : '${x.title} (ya publicado: versión nueva)',
              ),
            ),
        ],
      ),
    );
    if (chosen == null || !mounted) return;
    await _publish(chosen.id, previous: _publishedFrom(chosen.id));
  }

  /// Publica el caso del banco [localId] (como [previous] si ya existe).
  Future<void> _publish(String localId, {OfficialCase? previous}) => _run(() async {
        final source = ref.read(officialSourceProvider);
        final owner = ref.read(officialOwnerProvider)();
        if (source == null || owner == null) return;
        final local = await _db.evaluation.caseById(localId);
        if (local == null) {
          if (mounted) showMessage(context, 'Ese caso ya no está en tu banco.');
          return;
        }
        final questions = await _db.evaluation.questions(QuestionQuery(caseId: localId, limit: 500));
        final oc = OfficialCase.fromBank(
          local,
          questions,
          officialId: previous?.id ?? _db.ids.newId(),
          previous: previous,
        );
        final problems = [...OfficialCase.pendingReview(questions), ...oc.validateForPublish()];
        if (problems.isNotEmpty) {
          if (mounted) await _showProblems(problems);
          return;
        }
        if (!mounted) return;
        final ok = await confirmDialog(
          context,
          title: previous == null ? 'Publicar caso oficial' : 'Publicar la versión nueva',
          message: '«${oc.title}» (${officialSummary(oc.data, oc.questions.length)}) quedará visible '
              'para todos los usuarios con sesión.'
              '${previous == null ? '' : ' Sus copias se actualizarán al sincronizar.'}',
          confirmLabel: 'Publicar',
        );
        if (!ok || !mounted) return;
        final saved = await OfficialCatalogSync(_db, source).save(oc, OfficialStatus.published);
        await _db.officialCases.link(saved.id, localId);
        // Tu propia copia, para verlo como lo verán los usuarios.
        try {
          await refreshOfficialCatalog(_db, source, owner);
        } on Object {
          // Llegará con la siguiente sincronización.
        }
        if (mounted) showMessage(context, 'Publicado. Los usuarios lo recibirán al sincronizar.');
      });

  Future<void> _setStatus(OfficialCase oc, OfficialStatus status) async {
    final ok = await confirmDialog(
      context,
      title: status == OfficialStatus.retired ? 'Retirar caso' : 'Pasar a borrador',
      message: status == OfficialStatus.retired
          ? '«${oc.title}» dejará de aparecer en los exámenes de todos. Su historial se conserva.'
          : '«${oc.title}» dejará de aparecer en los exámenes de todos hasta que lo vuelvas a publicar.',
      confirmLabel: status == OfficialStatus.retired ? 'Retirar' : 'Pasar a borrador',
      destructive: status == OfficialStatus.retired,
    );
    if (!ok || !mounted) return;
    await _run(() async {
      final source = ref.read(officialSourceProvider);
      if (source == null) return;
      await OfficialCatalogSync(_db, source).save(oc, status);
      if (mounted) showMessage(context, 'Listo: «${oc.title}» ya no se muestra a los usuarios.');
    });
  }

  Future<void> _copyToBank(OfficialCase oc) => _run(() async {
        final local = await _db.officialCases.toBank(oc);
        if (!mounted) return;
        showMessage(context, 'Copiado a tu banco: edítalo en «Casos clínicos» y publica la versión nueva.');
        unawaited(context.push('/evaluacion/caso/${local.id}'));
      });

  Future<void> _delete(OfficialCase oc) async {
    final ok = await confirmDialog(
      context,
      title: 'Borrar borrador',
      message: '«${oc.title}» nunca se publicó. Se borrará del catálogo (tu banco no cambia).',
      confirmLabel: 'Borrar',
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _run(() async {
      await ref.read(officialSourceProvider)?.remove(oc.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final admin = ref.watch(isAdminProvider);
    final width = MediaQuery.sizeOf(context).width;
    final pad = width < 600 ? 12.0 : 24.0;
    final isAdmin = admin.value ?? false;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Administrar casos oficiales'),
        actions: [
          if (isAdmin) ...[
            IconButton(
              tooltip: 'Sugerencias de usuarios',
              onPressed: () => unawaited(context.push('/evaluacion/distrito/admin/sugerencias')),
              icon: const Icon(Icons.inbox_outlined),
            ),
            IconButton(
              tooltip: 'Estadísticas anónimas',
              onPressed: () => unawaited(context.push('/evaluacion/distrito/admin/estadisticas')),
              icon: const Icon(Icons.bar_chart_rounded),
            ),
          ],
        ],
      ),
      floatingActionButton: isAdmin && _cases != null
          ? FloatingActionButton.extended(
              heroTag: 'official-admin-fab',
              onPressed: _busy ? null : () => unawaited(_pickAndPublish()),
              icon: const Icon(Icons.publish_rounded),
              label: const Text('Publicar un caso de mi banco'),
            )
          : null,
      body: admin.isLoading
          ? const Center(child: CircularProgressIndicator())
          : !isAdmin
              ? const EmptyState(
                  icon: Icons.lock_outline_rounded,
                  title: 'Solo para el administrador',
                  message: 'Los casos oficiales los publica la cuenta administradora de Repasa.',
                )
              : _error != null
                  ? EmptyState(icon: Icons.cloud_off_rounded, title: 'Sin catálogo', message: _error)
                  : _cases == null
                      ? const Center(child: CircularProgressIndicator())
                      : ListView(
                          padding: EdgeInsets.fromLTRB(pad, 12, pad, 96),
                          children: [
                            ReadingWidth(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                Text(
                                  'Escribe el caso en tu banco («Casos clínicos»): presentación, etapas, '
                                  'preguntas con su etapa, referencias e imágenes. Marca cada pregunta como '
                                  '«Revisada» y publícalo aquí. Los usuarios no ven tu banco ni tus borradores.',
                                  style: TextStyle(color: c.muted),
                                ),
                                if (_busy) ...[
                                  const SizedBox(height: 10),
                                  const LinearProgressIndicator(),
                                ],
                                const SizedBox(height: 14),
                                if (_cases!.isEmpty)
                                  const EmptyState(
                                    icon: Icons.local_library_outlined,
                                    title: 'El catálogo está vacío',
                                    message: 'Publica tu primer caso con el botón de abajo.',
                                  ),
                                for (final oc in _cases!) _adminTile(context, oc),
                              ]),
                            ),
                          ],
                        ),
    );
  }

  Widget _adminTile(BuildContext context, OfficialCase oc) {
    final c = DistrictColors.of(context);
    final localId = _links[oc.id];
    final localTitle = localId == null ? null : _localTitles[localId];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassPanel(
        padding: EdgeInsets.zero,
        child: ListTile(
          leading: Icon(
            oc.status == OfficialStatus.published ? Icons.verified_rounded : Icons.edit_note_rounded,
            color: oc.status == OfficialStatus.published ? c.gold : c.muted,
          ),
          title: Text(oc.title),
          subtitle: Text(
            '${oc.status.label} · versión ${oc.revision} · ${officialSummary(oc.data, oc.questions.length)}\n'
            '${localTitle == null ? 'Sin caso de tu banco en este dispositivo' : 'Se publica desde «$localTitle»'}',
          ),
          isThreeLine: true,
          trailing: PopupMenuButton<String>(
            tooltip: 'Acciones',
            enabled: !_busy,
            onSelected: (v) {
              switch (v) {
                case 'publish':
                  unawaited(_publish(localId!, previous: oc));
                case 'draft':
                  unawaited(_setStatus(oc, OfficialStatus.draft));
                case 'retire':
                  unawaited(_setStatus(oc, OfficialStatus.retired));
                case 'copy':
                  unawaited(_copyToBank(oc));
                case 'delete':
                  unawaited(_delete(oc));
              }
            },
            itemBuilder: (_) => [
              if (localTitle != null)
                const PopupMenuItem(value: 'publish', child: Text('Publicar desde mi banco')),
              if (localTitle == null)
                const PopupMenuItem(value: 'copy', child: Text('Copiar a mi banco para editar')),
              if (oc.status == OfficialStatus.published) ...[
                const PopupMenuItem(value: 'draft', child: Text('Pasar a borrador')),
                const PopupMenuItem(value: 'retire', child: Text('Retirar')),
              ],
              if (oc.status != OfficialStatus.published && oc.publishedAt == null)
                const PopupMenuItem(value: 'delete', child: Text('Borrar borrador')),
            ],
          ),
        ),
      ),
    );
  }
}
