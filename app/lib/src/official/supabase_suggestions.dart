import 'package:repasa_core/repasa_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Sugerencias de casos y estadísticas anónimas en Supabase (tabla
/// `case_suggestions` y función `repasa_official_stats`). Quién ve o cambia
/// qué lo deciden las reglas del servidor (RLS).
class SupabaseCaseSuggestions implements CaseSuggestionSource {
  SupabaseCaseSuggestions(this.client);

  final SupabaseClient client;
  static const table = 'case_suggestions';
  static const _cols =
      'id, user_id, kind, official_case_id, title, body, case_content, status, admin_reply, created_at, updated_at';

  List<CaseSuggestion> _parse(List<Map<String, dynamic>> rows) => [
        for (final r in rows)
          if (CaseSuggestion.fromRow(r.cast<String, Object?>()) case final CaseSuggestion s) s,
      ];

  @override
  Future<void> submit(CaseSuggestion s) async {
    await client.from(table).insert(s.toInsertRow());
  }

  @override
  Future<List<CaseSuggestion>> mine() async {
    final uid = client.auth.currentUser?.id;
    if (uid == null) return const [];
    return _parse(await client.from(table).select(_cols).eq('user_id', uid).order('created_at', ascending: false));
  }

  @override
  Future<void> withdraw(String id) async {
    await client.from(table).delete().eq('id', id);
  }

  @override
  Future<List<CaseSuggestion>> all() async =>
      _parse(await client.from(table).select(_cols).order('created_at', ascending: false));

  @override
  Future<void> review(String id, SuggestionStatus status, String reply) async {
    await client.from(table).update({'status': status.id, 'admin_reply': reply.trim()}).eq('id', id);
  }

  @override
  Future<List<OfficialQuestionStats>> stats() async {
    final rows = await client.rpc<List<dynamic>>('repasa_official_stats');
    return [
      for (final r in rows.whereType<Map<dynamic, dynamic>>())
        if (OfficialQuestionStats.fromRow(r.cast<String, Object?>()) case final OfficialQuestionStats s) s,
    ];
  }
}
