import 'dart:convert';

import 'package:meta/meta.dart';

/// Modos del simulador clínico.
enum ClinicalMode {
  guardia('Guardia médica', 'Decisiones con tiempo límite, como en una guardia.'),
  investigacion('Investigación', 'Sin prisa: pides estudios, los interpretas y llegas al diagnóstico.');

  const ClinicalMode(this.label, this.description);
  final String label;
  final String description;

  static ClinicalMode? fromId(Object? id) {
    for (final m in values) {
      if (m.name == id) return m;
    }
    return null;
  }
}

/// Habilidad que mide una pregunta del simulador.
enum ClinicalSkill {
  decisiones('Toma de decisiones'),
  razonamiento('Razonamiento clínico'),
  diferencial('Diagnóstico diferencial'),
  interpretacion('Interpretación de estudios');

  const ClinicalSkill(this.label);
  final String label;

  static ClinicalSkill? fromId(Object? id) {
    for (final s in values) {
      if (s.name == id) return s;
    }
    return null;
  }
}

/// Referencia en formato Vancouver, con enlace verificable.
@immutable
class ClinicalReference {
  const ClinicalReference({required this.vancouver, required this.url});
  final String vancouver;
  final String url;
}

@immutable
class ClinicalOption {
  const ClinicalOption({required this.id, required this.text, required this.correct, required this.feedback});
  final String id;
  final String text;
  final bool correct;

  /// Por qué es correcta o no (se muestra al responder).
  final String feedback;
}

/// Estudio que se puede pedir en Investigación.
@immutable
class ClinicalStudy {
  const ClinicalStudy({required this.id, required this.name, required this.result, required this.useful});
  final String id;
  final String name;

  /// Resultado (ficticio) que se revela al pedirlo.
  final String result;

  /// Si es necesario para este caso. Pedir los innecesarios resta eficiencia.
  final bool useful;
}

enum ClinicalStepKind { question, orders }

/// Paso de un caso: una pregunta de opción única o, en Investigación, la
/// solicitud de estudios.
@immutable
class ClinicalStep {
  const ClinicalStep({
    required this.id,
    required this.kind,
    required this.text,
    this.findings = const [],
    this.question = '',
    this.skill = ClinicalSkill.razonamiento,
    this.seconds,
    this.options = const [],
    this.studies = const [],
    this.explanation = '',
    this.refs = const [],
  });

  final String id;
  final ClinicalStepKind kind;

  /// Lo que pasa en este momento del caso.
  final String text;

  /// Datos (signos vitales, exploración…), uno por línea.
  final List<String> findings;
  final String question;
  final ClinicalSkill skill;

  /// Segundos para decidir en Guardia (null = sin límite).
  final int? seconds;
  final List<ClinicalOption> options;
  final List<ClinicalStudy> studies;
  final String explanation;

  /// Números de las referencias del caso (empiezan en 1) que respaldan la
  /// explicación.
  final List<int> refs;

  ClinicalOption? get correctOption {
    for (final o in options) {
      if (o.correct) return o;
    }
    return null;
  }
}

/// Caso clínico FICTICIO, marcado como simulación.
@immutable
class ClinicalCase {
  const ClinicalCase({
    required this.id,
    required this.version,
    required this.mode,
    required this.title,
    required this.specialty,
    required this.summary,
    required this.steps,
    required this.references,
    required this.updated,
  });

  final String id;

  /// Sube cuando cambia el contenido: la aprobación anterior deja de valer.
  final int version;
  final ClinicalMode mode;
  final String title;
  final String specialty;
  final String summary;
  final List<ClinicalStep> steps;
  final List<ClinicalReference> references;

  /// Fecha en que se revisaron las fuentes (AAAA-MM-DD).
  final String updated;

  /// Preguntas (los pasos de estudios no cuentan como decisión).
  Iterable<ClinicalStep> get questions => steps.where((s) => s.kind == ClinicalStepKind.question);
}

/// Aviso que acompaña a todo caso.
const kSimulationNotice = 'SIMULACIÓN: caso ficticio con fines educativos. No describe a ningún paciente real '
    'y no sustituye el juicio clínico, las guías vigentes ni la supervisión docente.';

/// Paquete de casos leído de JSON, con los problemas encontrados.
@immutable
class ClinicalPack {
  const ClinicalPack({required this.id, required this.title, required this.cases, required this.problems});

  final String id;
  final String title;

  /// Solo los casos válidos.
  final List<ClinicalCase> cases;

  /// Problemas (los casos con alguno se descartan).
  final List<String> problems;

  static const maxCases = 200;

  ClinicalCase? byId(String id) {
    for (final c in cases) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Lee y valida un paquete. Un caso se descarta si le falta algo esencial:
  /// referencias, una sola opción correcta por pregunta, estudios útiles en
  /// Investigación o referencias citadas que no existen.
  static ClinicalPack parse(String source) {
    final problems = <String>[];
    Object? raw;
    try {
      raw = jsonDecode(source);
    } on FormatException catch (e) {
      return ClinicalPack(id: '', title: '', cases: const [], problems: ['JSON inválido: ${e.message}']);
    }
    if (raw is! Map) {
      return const ClinicalPack(id: '', title: '', cases: [], problems: ['El paquete debe ser un objeto JSON.']);
    }
    final cases = <ClinicalCase>[];
    final ids = <String>{};
    final rawCases = raw['cases'];
    if (rawCases is! List) problems.add('Falta la lista «cases».');
    for (final (i, c) in (rawCases is List ? rawCases : const []).take(maxCases).indexed) {
      final where = 'Caso ${i + 1}';
      final parsed = _case(c, where, problems);
      if (parsed == null) continue;
      if (!ids.add(parsed.id)) {
        problems.add('$where: id repetido «${parsed.id}».');
        continue;
      }
      cases.add(parsed);
    }
    return ClinicalPack(
      id: raw['pack'] is String ? raw['pack'] as String : '',
      title: raw['title'] is String ? raw['title'] as String : '',
      cases: cases,
      problems: problems,
    );
  }

  static String _str(Map<dynamic, dynamic> m, String k) => m[k] is String ? (m[k] as String).trim() : '';

  static ClinicalCase? _case(Object? c, String where, List<String> problems) {
    if (c is! Map) {
      problems.add('$where: no es un objeto.');
      return null;
    }
    final before = problems.length;
    final id = _str(c, 'id');
    final title = _str(c, 'title');
    final mode = ClinicalMode.fromId(c['mode']);
    final version = c['version'] is int ? c['version'] as int : 0;
    final at = id.isEmpty ? where : '$where («$id»)';
    if (id.isEmpty) problems.add('$at: falta «id».');
    if (title.isEmpty) problems.add('$at: falta «title».');
    if (mode == null) problems.add('$at: «mode» debe ser guardia o investigacion.');
    if (version < 1) problems.add('$at: «version» debe ser un entero ≥ 1.');
    final refs = <ClinicalReference>[];
    for (final r in (c['references'] is List ? c['references'] as List : const [])) {
      if (r is Map && _str(r, 'vancouver').isNotEmpty && _str(r, 'url').startsWith('https://')) {
        refs.add(ClinicalReference(vancouver: _str(r, 'vancouver'), url: _str(r, 'url')));
      } else {
        problems.add('$at: referencia sin «vancouver» o sin enlace https.');
      }
    }
    if (refs.isEmpty) problems.add('$at: necesita al menos una referencia verificable.');
    final steps = <ClinicalStep>[];
    final stepIds = <String>{};
    for (final (j, s) in (c['steps'] is List ? c['steps'] as List : const []).indexed) {
      final step = _step(s, '$at, paso ${j + 1}', refs.length, mode, problems);
      if (step == null) continue;
      if (!stepIds.add(step.id)) problems.add('$at: paso repetido «${step.id}».');
      steps.add(step);
    }
    if (!steps.any((s) => s.kind == ClinicalStepKind.question)) problems.add('$at: necesita al menos una pregunta.');
    if (problems.length != before || mode == null) return null;
    return ClinicalCase(
      id: id,
      version: version,
      mode: mode,
      title: title,
      specialty: _str(c, 'specialty'),
      summary: _str(c, 'summary'),
      steps: steps,
      references: refs,
      updated: _str(c, 'updated'),
    );
  }

  static List<String> _strings(Object? v) => [
        if (v is List)
          for (final x in v)
            if (x is String && x.trim().isNotEmpty) x.trim(),
      ];

  static ClinicalStep? _step(Object? s, String at, int refCount, ClinicalMode? mode, List<String> problems) {
    if (s is! Map) {
      problems.add('$at: no es un objeto.');
      return null;
    }
    final id = _str(s, 'id');
    final kind = s['type'] == 'orders' ? ClinicalStepKind.orders : ClinicalStepKind.question;
    if (id.isEmpty) problems.add('$at: falta «id».');
    final text = _str(s, 'text');
    if (text.isEmpty) problems.add('$at: falta «text».');
    final refs = <int>[
      if (s['refs'] is List)
        for (final r in s['refs'] as List)
          if (r is int) r,
    ];
    for (final r in refs) {
      if (r < 1 || r > refCount) problems.add('$at: cita la referencia $r, que no existe.');
    }
    final seconds = s['seconds'] is int ? s['seconds'] as int : null;
    if (kind == ClinicalStepKind.orders) {
      if (mode != ClinicalMode.investigacion) problems.add('$at: solo Investigación puede pedir estudios.');
      final studies = <ClinicalStudy>[];
      for (final st in (s['studies'] is List ? s['studies'] as List : const [])) {
        if (st is Map && _str(st, 'id').isNotEmpty && _str(st, 'name').isNotEmpty && _str(st, 'result').isNotEmpty) {
          studies.add(ClinicalStudy(
            id: _str(st, 'id'),
            name: _str(st, 'name'),
            result: _str(st, 'result'),
            useful: st['useful'] == true,
          ));
        } else {
          problems.add('$at: estudio incompleto (id, name, result).');
        }
      }
      if (studies.length < 2) problems.add('$at: hacen falta al menos 2 estudios para elegir.');
      if (!studies.any((x) => x.useful)) problems.add('$at: ningún estudio está marcado como útil.');
      if (refs.isEmpty) problems.add('$at: la explicación necesita referencias.');
      return ClinicalStep(
        id: id,
        kind: kind,
        text: text,
        findings: _strings(s['findings']),
        studies: studies,
        explanation: _str(s, 'explanation'),
        refs: refs,
      );
    }
    final question = _str(s, 'question');
    if (question.isEmpty) problems.add('$at: falta «question».');
    final skill = ClinicalSkill.fromId(s['skill']);
    if (skill == null) problems.add('$at: «skill» no válida.');
    final options = <ClinicalOption>[];
    for (final o in (s['options'] is List ? s['options'] as List : const [])) {
      if (o is Map && _str(o, 'id').isNotEmpty && _str(o, 'text').isNotEmpty && _str(o, 'feedback').isNotEmpty) {
        options.add(ClinicalOption(
          id: _str(o, 'id'),
          text: _str(o, 'text'),
          correct: o['correct'] == true,
          feedback: _str(o, 'feedback'),
        ));
      } else {
        problems.add('$at: opción incompleta (id, text, feedback).');
      }
    }
    if (options.length < 2) problems.add('$at: hacen falta al menos 2 opciones.');
    if (options.where((o) => o.correct).length != 1) problems.add('$at: debe haber exactamente una opción correcta.');
    if (_str(s, 'explanation').isEmpty) problems.add('$at: falta «explanation».');
    if (refs.isEmpty) problems.add('$at: la explicación necesita referencias.');
    if (seconds != null && (seconds < 15 || seconds > 600)) problems.add('$at: «seconds» debe estar entre 15 y 600.');
    return ClinicalStep(
      id: id,
      kind: kind,
      text: text,
      findings: _strings(s['findings']),
      question: question,
      skill: skill ?? ClinicalSkill.razonamiento,
      seconds: seconds,
      options: options,
      explanation: _str(s, 'explanation'),
      refs: refs,
    );
  }
}
