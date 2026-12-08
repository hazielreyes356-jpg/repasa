import 'package:meta/meta.dart';

import '../data/database.dart';
import '../domain/preferences.dart';
import '../knowledge/skill_tree.dart';
import 'atmosphere.dart';

enum CampActionKind { overdue, today, riskDistrict, exam, recovery, classify, rest }

/// Una acción recomendada para hoy.
@immutable
class CampAction {
  const CampAction({required this.kind, required this.title, required this.detail, this.targetId});

  final CampActionKind kind;
  final String title;
  final String detail;

  /// Distrito o examen al que lleva (si aplica).
  final String? targetId;
}

/// Consejo de un compañero (por reglas; no es IA).
@immutable
class CampAdvice {
  const CampAdvice({required this.companionId, required this.text});

  /// Id del compañero (`jei` = Blair Danforth, `h` = Hunter Cross, `adam` = Alessandro Salvatore).
  final String companionId;
  final String text;
}

/// Datos reales con los que se arma el plan del campamento.
@immutable
class CampFacts {
  const CampFacts({
    required this.overdue,
    required this.dueToday,
    this.riskDistricts = const [],
    this.recovery = 0,
    this.unclassified = 0,
    this.examId,
    this.examTitle,
    this.examDays,
  });

  final int overdue;
  final int dueToday;

  /// Distritos en riesgo: (id, nombre).
  final List<(String, String)> riskDistricts;

  /// Tarjetas recomendadas para recuperación guiada.
  final int recovery;

  /// Errores de los últimos 30 días sin clasificar.
  final int unclassified;
  final String? examId;
  final String? examTitle;

  /// Días hasta el examen más cercano (0 = hoy).
  final int? examDays;
}

@immutable
class CampPlan {
  const CampPlan({required this.actions, required this.advice});
  final List<CampAction> actions;
  final CampAdvice advice;
}

/// Ordena lo que conviene hacer hoy. Primero lo atrasado (FSRS estima que es
/// lo que más se está olvidando), luego lo de hoy, los distritos en riesgo,
/// el examen cercano y el trabajo con errores. Nunca inventa tareas: si no
/// hay nada pendiente, propone descansar.
abstract final class CampPlanner {
  /// Un examen entra en el plan si faltan como mucho estos días.
  static const examWindowDays = 14;
  static const maxRiskDistricts = 2;

  static CampPlan plan(CampFacts f) {
    final out = <CampAction>[];
    if (f.overdue > 0) {
      out.add(CampAction(
        kind: CampActionKind.overdue,
        title: f.overdue == 1 ? 'Ponerte al día: 1 repaso atrasado' : 'Ponerte al día: ${f.overdue} repasos atrasados',
        detail: 'FSRS estima que son los que más se te están olvidando. Empieza por aquí.',
      ));
    }
    if (f.dueToday > 0) {
      out.add(CampAction(
        kind: CampActionKind.today,
        title: f.dueToday == 1 ? '1 repaso de hoy' : '${f.dueToday} repasos de hoy',
        detail: 'Lo que FSRS programó para hoy.',
      ));
    }
    for (final (id, name) in f.riskDistricts.take(maxRiskDistricts)) {
      out.add(CampAction(
        kind: CampActionKind.riskDistrict,
        title: 'Distrito en riesgo: $name',
        detail: 'Tu recuerdo estimado bajó del 80 %. Estúdialo para recuperarlo.',
        targetId: id,
      ));
    }
    final days = f.examDays;
    if (f.examId != null && days != null && days >= 0 && days <= examWindowDays) {
      out.add(CampAction(
        kind: CampActionKind.exam,
        title: '${f.examTitle ?? 'Examen'}: ${days == 0 ? 'es hoy' : days == 1 ? 'mañana' : 'en $days días'}',
        detail: 'Sigue el plan del examen para hoy.',
        targetId: f.examId,
      ));
    }
    if (f.recovery > 0) {
      out.add(CampAction(
        kind: CampActionKind.recovery,
        title: f.recovery == 1 ? '1 tarjeta para recuperación guiada' : '${f.recovery} tarjetas para recuperación guiada',
        detail: 'Las olvidas una y otra vez: trabájalas paso a paso.',
      ));
    }
    if (f.unclassified > 0) {
      out.add(CampAction(
        kind: CampActionKind.classify,
        title: f.unclassified == 1 ? '1 error sin clasificar' : '${f.unclassified} errores sin clasificar',
        detail: 'Saber por qué fallas ayuda a ver tus patrones.',
      ));
    }
    if (out.isEmpty) {
      out.add(const CampAction(
        kind: CampActionKind.rest,
        title: 'Todo al día',
        detail: 'Descansar también cuenta. Si quieres seguir, estudia tarjetas nuevas o haz un combate.',
      ));
    }
    return CampPlan(actions: out, advice: _advice(f, out.first.kind));
  }

  static CampAdvice _advice(CampFacts f, CampActionKind top) => switch (top) {
        CampActionKind.overdue => CampAdvice(
            companionId: 'jei',
            text: f.overdue >= StudyWeather.stormOverdue
                ? 'Se acumuló bastante. No intentes todo de golpe: una sesión corta hoy y otra mañana.'
                : 'Lo atrasado primero. Cuando lo termines, el resto del día es tuyo.',
          ),
        CampActionKind.today => const CampAdvice(
            companionId: 'adam',
            text: 'Ronda de hoy y listo. Responde con honestidad: FSRS aprende de cada calificación.',
          ),
        CampActionKind.riskDistrict => const CampAdvice(
            companionId: 'h',
            text: 'Un distrito se está quedando atrás. Nadie se queda atrás: vamos por él.',
          ),
        CampActionKind.exam => const CampAdvice(
            companionId: 'jei',
            text: 'El examen se acerca. Sigue el plan del día: pocas tarjetas bien hechas valen más.',
          ),
        CampActionKind.recovery || CampActionKind.classify => const CampAdvice(
            companionId: 'adam',
            text: 'Hoy toca revisar errores. Un fallo entendido ya no es el mismo fallo.',
          ),
        CampActionKind.rest => const CampAdvice(
            companionId: 'h',
            text: 'Todo al día. Descansa y vuelve mañana: FSRS te tendrá lista la siguiente ronda.',
          ),
      };
}

/// Reúne los datos reales del plan del campamento.
class CampRepository {
  CampRepository(this._db);

  final RepasaDatabase _db;

  Future<CampFacts> facts({required StudyPreferences prefs}) async {
    final weather = await _db.atmosphere.studyWeather(prefs: prefs);
    final overview = await _db.skills.overview(await _db.districts.load(), prefs: prefs);
    final errors = await _db.errors.recent(prefs: prefs);
    String? examId;
    String? examTitle;
    int? examDays;
    for (final e in await _db.exams.all()) {
      final days = _db.exams.daysLeft(e, prefs);
      if (days < 0) continue;
      if (examDays == null || days < examDays) {
        examId = e.id;
        examTitle = e.subject;
        examDays = days;
      }
    }
    return CampFacts(
      overdue: weather.overdue,
      dueToday: weather.dueToday,
      riskDistricts: [
        for (final d in overview)
          if (d.stats.state == SkillState.atRisk) (d.district.id, d.district.name),
      ],
      recovery: errors.where((e) => e.needsRecovery).length,
      unclassified: errors.where((e) => e.type == null).length,
      examId: examId,
      examTitle: examTitle,
      examDays: examDays,
    );
  }

  Future<CampPlan> plan({required StudyPreferences prefs}) async => CampPlanner.plan(await facts(prefs: prefs));
}
