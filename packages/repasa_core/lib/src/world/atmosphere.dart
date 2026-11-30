import 'dart:convert';

import 'package:meta/meta.dart';

import '../data/database.dart';
import '../db/sql_executor.dart';
import '../domain/preferences.dart';

/// Perfil gráfico de ESTE dispositivo (no se sincroniza: un teléfono modesto
/// y una computadora pueden usar niveles distintos). Se combina con
/// «Animaciones y efectos» y con «reducir movimiento» del sistema: siempre
/// gana lo más sobrio.
enum GraphicsProfile {
  low('Bajo', 'Escenas fijas, sin partículas ni clima animado. Para equipos modestos o ahorrar batería.'),
  medium('Medio', 'Escenas animadas y clima dibujado sin movimiento; sin partículas.'),
  high('Alto', 'Escenas, partículas y clima animados.'),
  cinematic('Cinematográfico', 'Como Alto, con más partículas, niebla en capas y relámpagos en las tormentas.');

  const GraphicsProfile(this.label, this.description);
  final String label;
  final String description;

  /// La escena puede animarse (luz, estandartes, nubes).
  bool get animatedScene => this != low;

  /// Cenizas y brasas.
  bool get particles => index >= high.index;

  /// Multiplicador de partículas.
  double get particleDensity => switch (this) {
        low || medium => 0.0,
        high => 1.0,
        cinematic => 1.6,
      };

  /// Clima dibujado (nubes, lluvia, niebla).
  bool get weatherLayer => this != low;

  /// Clima con movimiento (lluvia que cae, niebla que se desplaza).
  bool get animatedWeather => index >= high.index;

  /// Relámpagos y niebla en varias capas.
  bool get cinematicExtras => this == cinematic;
}

/// Momento del día (hora local del dispositivo).
enum DayPhase {
  dawn('Amanecer'),
  day('Día'),
  dusk('Atardecer'),
  night('Noche');

  const DayPhase(this.label);
  final String label;

  /// 5–7 h amanecer, 8–17 h día, 18–19 h atardecer, 20–4 h noche.
  static DayPhase at(DateTime local) {
    final h = local.hour;
    if (h >= 5 && h < 8) return dawn;
    if (h >= 8 && h < 18) return day;
    if (h >= 18 && h < 20) return dusk;
    return night;
  }
}

/// Cómo se elige el momento del día de las escenas.
enum TimeOfDayMode {
  auto('Según tu hora'),
  dawn('Siempre amanecer'),
  day('Siempre de día'),
  dusk('Siempre atardecer'),
  night('Siempre de noche'),
  off('Sin efecto');

  const TimeOfDayMode(this.label);
  final String label;

  /// Momento a dibujar (null = sin efecto).
  DayPhase? phaseAt(DateTime local) => switch (this) {
        auto => DayPhase.at(local),
        dawn => DayPhase.dawn,
        day => DayPhase.day,
        dusk => DayPhase.dusk,
        night => DayPhase.night,
        off => null,
      };
}

enum Weather {
  clear('Despejado'),
  cloudy('Nublado'),
  rain('Lluvia'),
  storm('Tormenta'),
  fog('Niebla');

  const Weather(this.label);
  final String label;
}

/// Cómo se elige el clima. «Según tu estudio» lo calcula con tus repasos
/// pendientes; no es el clima real de tu ciudad (no se pide ubicación).
enum WeatherMode {
  study('Según tu estudio'),
  clear('Despejado'),
  cloudy('Nublado'),
  rain('Lluvia'),
  storm('Tormenta'),
  fog('Niebla'),
  off('Sin clima');

  const WeatherMode(this.label);
  final String label;

  /// Clima fijo elegido (null = según el estudio o sin clima).
  Weather? get fixed => switch (this) {
        clear => Weather.clear,
        cloudy => Weather.cloudy,
        rain => Weather.rain,
        storm => Weather.storm,
        fog => Weather.fog,
        study || off => null,
      };
}

/// Ajustes gráficos de este dispositivo.
@immutable
class GraphicsSettings {
  const GraphicsSettings({
    this.profile = GraphicsProfile.high,
    this.timeOfDay = TimeOfDayMode.auto,
    this.weather = WeatherMode.study,
  });

  final GraphicsProfile profile;
  final TimeOfDayMode timeOfDay;
  final WeatherMode weather;

  GraphicsSettings copyWith({GraphicsProfile? profile, TimeOfDayMode? timeOfDay, WeatherMode? weather}) =>
      GraphicsSettings(
        profile: profile ?? this.profile,
        timeOfDay: timeOfDay ?? this.timeOfDay,
        weather: weather ?? this.weather,
      );

  Map<String, Object?> toJson() => {'profile': profile.name, 'timeOfDay': timeOfDay.name, 'weather': weather.name};

  static T _byName<T extends Enum>(List<T> values, Object? name, T fallback) {
    for (final v in values) {
      if (v.name == name) return v;
    }
    return fallback;
  }

  static GraphicsSettings fromJson(Object? j) {
    if (j is! Map) return const GraphicsSettings();
    const d = GraphicsSettings();
    return GraphicsSettings(
      profile: _byName(GraphicsProfile.values, j['profile'], d.profile),
      timeOfDay: _byName(TimeOfDayMode.values, j['timeOfDay'], d.timeOfDay),
      weather: _byName(WeatherMode.values, j['weather'], d.weather),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GraphicsSettings &&
      other.profile == profile &&
      other.timeOfDay == timeOfDay &&
      other.weather == weather;

  @override
  int get hashCode => Object.hash(profile, timeOfDay, weather);
}

/// Clima calculado con tus repasos pendientes.
@immutable
class StudyWeather {
  const StudyWeather({required this.weather, required this.overdue, required this.dueToday});

  final Weather weather;

  /// Repasos que vencieron antes de hoy y siguen sin hacerse.
  final int overdue;

  /// Repasos que vencen hoy (sin contar los atrasados).
  final int dueToday;

  /// A partir de cuántos atrasados hay tormenta.
  static const stormOverdue = 50;

  /// Despejado sin pendientes; nublado si solo quedan los de hoy; lluvia con
  /// atrasados; tormenta con [stormOverdue] o más atrasados.
  factory StudyWeather.from({required int overdue, required int dueToday}) => StudyWeather(
        weather: overdue >= stormOverdue
            ? Weather.storm
            : overdue > 0
                ? Weather.rain
                : dueToday > 0
                    ? Weather.cloudy
                    : Weather.clear,
        overdue: overdue,
        dueToday: dueToday,
      );

  /// Explicación en una frase.
  String get reason => switch (weather) {
        Weather.storm => 'Tormenta: tienes $overdue repasos atrasados.',
        Weather.rain => overdue == 1 ? 'Lluvia: tienes 1 repaso atrasado.' : 'Lluvia: tienes $overdue repasos atrasados.',
        Weather.cloudy =>
          dueToday == 1 ? 'Nublado: te queda 1 repaso para hoy.' : 'Nublado: te quedan $dueToday repasos para hoy.',
        Weather.clear => 'Despejado: no tienes repasos pendientes.',
        Weather.fog => 'Niebla.',
      };
}

/// Lo que se dibuja: momento del día y clima (cualquiera puede faltar).
@immutable
class Atmosphere {
  const Atmosphere({this.phase, this.weather, this.reason});

  final DayPhase? phase;
  final Weather? weather;

  /// Por qué hace este clima (solo con «Según tu estudio»).
  final String? reason;

  static const none = Atmosphere();

  @override
  bool operator ==(Object other) =>
      other is Atmosphere && other.phase == phase && other.weather == weather && other.reason == reason;

  @override
  int get hashCode => Object.hash(phase, weather, reason);
}

/// Ajustes gráficos (locales) y clima de estudio.
class AtmosphereRepository {
  AtmosphereRepository(this._db);

  final RepasaDatabase _db;

  /// Clave local (tabla `sync_meta`, que no se sincroniza).
  static const metaKey = 'graphics';

  Future<GraphicsSettings> graphics() async {
    final raw = await _db.getMeta(metaKey);
    if (raw == null) return const GraphicsSettings();
    try {
      return GraphicsSettings.fromJson(jsonDecode(raw));
    } on FormatException {
      return const GraphicsSettings();
    }
  }

  Future<void> saveGraphics(GraphicsSettings s) async {
    await _db.setMeta(metaKey, jsonEncode(s.toJson()));
    _db.notify({Tables.device});
  }

  /// Repasos atrasados y de hoy (tarjetas ya estudiadas, activas).
  Future<StudyWeather> studyWeather({required StudyPreferences prefs}) async {
    final calc = _db.dayCalculator(prefs.dayStartHour);
    final now = _db.clock.nowUtc();
    final start = calc.startOfStudyDay(now).millisecondsSinceEpoch;
    final end = calc.endOfStudyDay(now).millisecondsSinceEpoch;
    final rows = await _db.executor.select(
      'SELECT COALESCE(SUM(CASE WHEN c.due < ? THEN 1 ELSE 0 END), 0) AS overdue, '
      'COALESCE(SUM(CASE WHEN c.due >= ? AND c.due < ? THEN 1 ELSE 0 END), 0) AS today '
      'FROM cards c JOIN notes n ON n.id = c.note_id JOIN decks k ON k.id = c.deck_id '
      'WHERE c.deleted = 0 AND n.deleted = 0 AND c.suspended = 0 AND k.deleted = 0 AND k.archived = 0 '
      'AND c.state > 0',
      [start, start, end],
    );
    return StudyWeather.from(overdue: rows.first.int_('overdue'), dueToday: rows.first.int_('today'));
  }

  /// Momento del día y clima a dibujar ahora.
  Future<Atmosphere> current({required StudyPreferences prefs, GraphicsSettings? settings}) async {
    final s = settings ?? await graphics();
    final phase = s.timeOfDay.phaseAt(_db.clock.nowUtc().toLocal());
    switch (s.weather) {
      case WeatherMode.off:
        return Atmosphere(phase: phase);
      case WeatherMode.study:
        final w = await studyWeather(prefs: prefs);
        return Atmosphere(phase: phase, weather: w.weather, reason: w.reason);
      default:
        return Atmosphere(phase: phase, weather: s.weather.fixed);
    }
  }
}
