/// Cálculo del "día de estudio".
///
/// Igual que en otras aplicaciones de repetición espaciada, el día no cambia a
/// medianoche sino a una hora configurable (por defecto 4:00), para que una
/// sesión nocturna cuente en el día en que empezó.
///
/// Todos los instantes se almacenan en milisegundos UTC; la conversión a la
/// zona horaria local se hace únicamente aquí. Las funciones aceptan un
/// [toLocal] opcional para poder probar zonas horarias y cambios de horario
/// de verano sin depender de la configuración de la máquina.
class StudyDayCalculator {
  StudyDayCalculator({
    this.dayStartHour = 4,
    DateTime Function(DateTime utc)? toLocal,
    DateTime Function(int y, int m, int d, int h)? localToUtc,
  })  : assert(dayStartHour >= 0 && dayStartHour <= 23),
        _toLocal = toLocal ?? ((u) => u.toLocal()),
        _localToUtc = localToUtc ??
            ((y, m, d, h) => DateTime(y, m, d, h).toUtc());

  final int dayStartHour;
  final DateTime Function(DateTime utc) _toLocal;
  final DateTime Function(int y, int m, int d, int h) _localToUtc;

  /// Fecha civil (año, mes, día) del día de estudio que contiene [instantUtc].
  DateTime studyDate(DateTime instantUtc) {
    final local = _toLocal(instantUtc.toUtc());
    var date = DateTime.utc(local.year, local.month, local.day);
    if (local.hour < dayStartHour) {
      date = date.subtract(const Duration(days: 1));
    }
    return date; // solo se usan año/mes/día
  }

  /// Clave entera del día (días desde 1970-01-01 de la fecha civil).
  int dayKey(DateTime instantUtc) =>
      studyDate(instantUtc).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;

  /// Fecha civil correspondiente a una clave de día.
  DateTime dateFromKey(int key) =>
      DateTime.fromMillisecondsSinceEpoch(key * Duration.millisecondsPerDay,
          isUtc: true);

  /// Instante UTC en que comienza el día de estudio que contiene [instantUtc].
  DateTime startOfStudyDay(DateTime instantUtc) {
    final d = studyDate(instantUtc);
    return _localToUtc(d.year, d.month, d.day, dayStartHour);
  }

  /// Instante UTC en que termina (comienzo del siguiente día de estudio).
  DateTime endOfStudyDay(DateTime instantUtc) {
    final d = studyDate(instantUtc).add(const Duration(days: 1));
    return _localToUtc(d.year, d.month, d.day, dayStartHour);
  }

  /// Inicio UTC del día de estudio identificado por [key].
  DateTime startOfKey(int key) {
    final d = dateFromKey(key);
    return _localToUtc(d.year, d.month, d.day, dayStartHour);
  }
}
