import 'package:meta/meta.dart';

import '../scheduling/fsrs_scheduler.dart';

/// Cómo intercalar tarjetas nuevas y repasos en una sesión.
enum NewReviewOrder {
  mixed('Intercaladas'),
  newFirst('Nuevas primero'),
  reviewsFirst('Repasos primero');

  const NewReviewOrder(this.label);
  final String label;
}

/// Preferencias de estudio (se sincronizan entre dispositivos).
@immutable
class StudyPreferences {
  const StudyPreferences({
    this.scheduler = const SchedulerSettings(),
    this.newPerDay = 20,
    this.reviewsPerDay = 200,
    this.dayStartHour = 4,
    this.order = NewReviewOrder.mixed,
    this.learnAhead = const Duration(minutes: 20),
    this.maxAnswerSeconds = 60,
    this.showIntervals = true,
  });

  final SchedulerSettings scheduler;

  /// Límites diarios globales (los mazos pueden tener los suyos).
  final int newPerDay;
  final int reviewsPerDay;

  /// Hora local en la que empieza un nuevo día de estudio (0–23).
  final int dayStartHour;
  final NewReviewOrder order;

  /// Si no queda nada más, se muestran antes de tiempo las tarjetas en
  /// aprendizaje que vencen dentro de este margen.
  final Duration learnAhead;

  /// Tope del tiempo registrado por respuesta (para estadísticas realistas).
  final int maxAnswerSeconds;
  final bool showIntervals;

  List<String> validate() => [
        ...scheduler.validate(),
        if (newPerDay < 0 || newPerDay > 9999)
          'Las tarjetas nuevas por día deben estar entre 0 y 9999.',
        if (reviewsPerDay < 0 || reviewsPerDay > 99999)
          'Los repasos por día deben estar entre 0 y 99 999.',
        if (dayStartHour < 0 || dayStartHour > 23)
          'La hora de inicio del día debe estar entre 0 y 23.',
        if (maxAnswerSeconds < 5 || maxAnswerSeconds > 3600)
          'El tiempo máximo por respuesta debe estar entre 5 y 3600 s.',
      ];

  StudyPreferences copyWith({
    SchedulerSettings? scheduler,
    int? newPerDay,
    int? reviewsPerDay,
    int? dayStartHour,
    NewReviewOrder? order,
    Duration? learnAhead,
    int? maxAnswerSeconds,
    bool? showIntervals,
  }) =>
      StudyPreferences(
        scheduler: scheduler ?? this.scheduler,
        newPerDay: newPerDay ?? this.newPerDay,
        reviewsPerDay: reviewsPerDay ?? this.reviewsPerDay,
        dayStartHour: dayStartHour ?? this.dayStartHour,
        order: order ?? this.order,
        learnAhead: learnAhead ?? this.learnAhead,
        maxAnswerSeconds: maxAnswerSeconds ?? this.maxAnswerSeconds,
        showIntervals: showIntervals ?? this.showIntervals,
      );

  Map<String, Object?> toJson() => {
        'scheduler': scheduler.toJson(),
        'newPerDay': newPerDay,
        'reviewsPerDay': reviewsPerDay,
        'dayStartHour': dayStartHour,
        'order': order.name,
        'learnAheadMinutes': learnAhead.inMinutes,
        'maxAnswerSeconds': maxAnswerSeconds,
        'showIntervals': showIntervals,
      };

  static StudyPreferences fromJson(Map<String, Object?> j) {
    const d = StudyPreferences();
    return StudyPreferences(
      scheduler: j['scheduler'] is Map
          ? SchedulerSettings.fromJson(
              (j['scheduler'] as Map).cast<String, Object?>())
          : d.scheduler,
      newPerDay: (j['newPerDay'] as num?)?.toInt() ?? d.newPerDay,
      reviewsPerDay: (j['reviewsPerDay'] as num?)?.toInt() ?? d.reviewsPerDay,
      dayStartHour: (j['dayStartHour'] as num?)?.toInt() ?? d.dayStartHour,
      order: NewReviewOrder.values.firstWhere(
        (o) => o.name == j['order'],
        orElse: () => d.order,
      ),
      learnAhead: Duration(
          minutes: (j['learnAheadMinutes'] as num?)?.toInt() ??
              d.learnAhead.inMinutes),
      maxAnswerSeconds:
          (j['maxAnswerSeconds'] as num?)?.toInt() ?? d.maxAnswerSeconds,
      showIntervals: j['showIntervals'] as bool? ?? d.showIntervals,
    );
  }
}

enum ThemePreference { system, light, dark }

/// Preferencias de apariencia (se sincronizan).
@immutable
class AppearancePreferences {
  const AppearancePreferences({
    this.theme = ThemePreference.system,
    this.seedColor = 0xFF3D6FB6,
    this.cardTextScale = 1.0,
  });

  final ThemePreference theme;

  /// Color base ARGB del tema.
  final int seedColor;

  /// Escala del texto de las tarjetas (0.8–1.6).
  final double cardTextScale;

  AppearancePreferences copyWith({
    ThemePreference? theme,
    int? seedColor,
    double? cardTextScale,
  }) =>
      AppearancePreferences(
        theme: theme ?? this.theme,
        seedColor: seedColor ?? this.seedColor,
        cardTextScale: cardTextScale ?? this.cardTextScale,
      );

  Map<String, Object?> toJson() => {
        'theme': theme.name,
        'seedColor': seedColor,
        'cardTextScale': cardTextScale,
      };

  static AppearancePreferences fromJson(Map<String, Object?> j) {
    const d = AppearancePreferences();
    return AppearancePreferences(
      theme: ThemePreference.values.firstWhere(
        (t) => t.name == j['theme'],
        orElse: () => d.theme,
      ),
      seedColor: (j['seedColor'] as num?)?.toInt() ?? d.seedColor,
      cardTextScale:
          ((j['cardTextScale'] as num?)?.toDouble() ?? d.cardTextScale)
              .clamp(0.8, 1.6)
              .toDouble(),
    );
  }
}
