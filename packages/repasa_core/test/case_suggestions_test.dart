import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

// Datos de prueba que se notan falsos (sin contenido médico).

OfficialCase caseFromBank() => OfficialCase(
      data: const QuestionCase(
        id: 'caso-del-usuario',
        title: 'Caso de prueba del usuario',
        description: 'Presentación de prueba',
        specialty: 'Especialidad de prueba',
        topic: 'Tema de prueba',
        stages: [CaseStage(title: 'Estudios', content: 'Resultados de prueba')],
      ),
      questions: [
        BankQuestion(
          id: 'pregunta-1',
          stem: 'Pregunta de prueba 1',
          options: [for (final k in ['A', 'B', 'C', 'D']) QuestionOption(k, 'Opción $k de prueba')],
          answer: 'B',
          explanation: 'Explicación de prueba',
          caseStage: 1,
        ),
      ],
    );

void main() {
  group('Sugerencias', () {
    test('validación: título, texto, caso a mejorar y caso completo', () {
      expect(const CaseSuggestion(id: 's1', kind: SuggestionKind.request, title: '', body: 'Texto').validate(),
          contains('Escribe un título.'));
      expect(const CaseSuggestion(id: 's1', kind: SuggestionKind.request, title: 'Pedido de prueba').validate(),
          contains('Cuéntale al administrador qué propones.'));
      expect(const CaseSuggestion(id: 's1', kind: SuggestionKind.improve, title: 'Mejora', body: 'Texto').validate(),
          contains('Elige el caso que quieres mejorar.'));
      expect(
          const CaseSuggestion(id: 's1', kind: SuggestionKind.improve, title: 'Mejora', body: 'Texto', officialCaseId: 'c1')
              .validate(),
          isEmpty);
      expect(const CaseSuggestion(id: 's1', kind: SuggestionKind.fullCase, title: 'Caso').validate(),
          contains('Falta el caso.'));
      expect(CaseSuggestion(id: 's1', kind: SuggestionKind.request, title: 'x' * 201, body: 'y').validate(),
          contains(startsWith('El título es demasiado largo')));
      expect(CaseSuggestion(id: 's1', kind: SuggestionKind.request, title: 'Pedido', body: 'y' * 5001).validate(),
          contains(startsWith('El texto es demasiado largo')));
    });

    test('fila para el servidor y de vuelta (el servidor pone autor, estado y fechas)', () {
      const s = CaseSuggestion(
          id: 's1', kind: SuggestionKind.improve, title: ' Mejora de prueba ', body: ' Texto ', officialCaseId: 'c1');
      expect(s.toInsertRow(), {
        'id': 's1',
        'kind': 'improve',
        'official_case_id': 'c1',
        'title': 'Mejora de prueba',
        'body': 'Texto',
        'case_content': null,
      });
      final back = CaseSuggestion.fromRow({
        ...s.toInsertRow(),
        'user_id': 'usuario-de-prueba',
        'status': 'reviewing',
        'admin_reply': 'Respuesta de prueba',
        'created_at': '2026-12-13T08:00:00+00:00',
      })!;
      expect((back.kind, back.status, back.adminReply, back.userId, back.editable),
          (SuggestionKind.improve, SuggestionStatus.reviewing, 'Respuesta de prueba', 'usuario-de-prueba', false));
      expect(back.createdAt, DateTime.utc(2026, 12, 13, 8));
      expect(CaseSuggestion.fromRow({'id': 1}), isNull);
      expect(SuggestionStatus.parse('raro'), SuggestionStatus.sent);
    });

    test('caso completo: viaja entero y vuelve como borrador para el administrador', () {
      final s = CaseSuggestion.fullCase(id: 's2', oc: caseFromBank(), body: 'Nota de prueba');
      expect(s.validate(), isEmpty);
      expect(s.title, 'Caso de prueba del usuario');
      var n = 0;
      String ids() => 'nuevo-${n++}';
      final oc = s.submittedCase(ids)!;
      expect(oc.id, 'nuevo-0');
      expect(oc.questions.single.id, 'nuevo-1');
      expect(oc.status, OfficialStatus.draft);
      expect((oc.data.specialty, oc.data.topic), ('Especialidad de prueba', 'Tema de prueba'));
      expect(oc.data.description, 'Presentación de prueba');
      expect(oc.data.stages.single.title, 'Estudios');
      expect(oc.questions.single.stem, 'Pregunta de prueba 1');
      expect(oc.questions.single.caseStage, 1);
      expect(const CaseSuggestion(id: 's3', kind: SuggestionKind.request, title: 'x').submittedCase(ids), isNull);
    });
  });

  group('Estadísticas anónimas', () {
    test('porcentaje solo con datos suficientes', () {
      final ok = OfficialQuestionStats.fromRow({
        'official_question_id': 'q1',
        'enough': true,
        'people': 6,
        'answers': 8,
        'correct': 6,
        'top_wrong_key': 'B',
        'top_wrong_count': 2,
      })!;
      expect(ok.percentCorrect, 75);
      expect((ok.topWrongKey, ok.topWrongCount, ok.people), ('B', 2, 6));
      final few = OfficialQuestionStats.fromRow({'official_question_id': 'q2', 'enough': false})!;
      expect(few.percentCorrect, isNull);
      expect(few.people, isNull);
      expect(OfficialQuestionStats.fromRow({}), isNull);
    });
  });
}
