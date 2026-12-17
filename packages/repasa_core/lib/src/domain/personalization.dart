/// Preferencias de personalización ("Tu distrito, tu historia"), de música y
/// de aspecto de los mazos. Son solo visuales: nunca tocan tarjetas,
/// historiales ni la programación FSRS. Se guardan en `settings` y se
/// sincronizan como el resto de ajustes (última escritura gana por clave).
library;

T _enumByName<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

double _unit(Object? v, double fallback) {
  final d = (v as num?)?.toDouble();
  if (d == null || d.isNaN) return fallback;
  return d.clamp(0.0, 1.0).toDouble();
}

String? _optString(Object? v, {int max = 200}) {
  if (v is! String || v.isEmpty) return null;
  return v.length > max ? v.substring(0, max) : v;
}

/// Tema visual de toda la app.
enum VisualTheme {
  district('Academia del Distrito'),
  classic('Clásico');

  const VisualTheme(this.label);
  final String label;
}

/// Fondo cinematográfico (dibujado por código) o una imagen propia.
enum SceneBackground {
  arena('Arena al amanecer'),
  forest('Bosque en penumbra'),
  citadel('Ciudadela de los estandartes'),
  ashes('Llanura de ceniza'),
  custom('Imagen propia');

  const SceneBackground(this.label);
  final String label;
}

/// Nivel de animaciones (además, se respeta "reducir movimiento" del sistema).
enum MotionLevel {
  full('Completas'),
  reduced('Reducidas'),
  off('Desactivadas');

  const MotionLevel(this.label);
  final String label;
}

/// Diseño de los corazones. Algunos se desbloquean con insignias.
enum HeartStyle {
  classic('Clásico', null),
  flame('Llama', 'arena_win'),
  crystal('Cristal carmesí', 'quell_win');

  const HeartStyle(this.label, this.unlockBadge);
  final String label;

  /// Insignia necesaria (`null` = disponible siempre).
  final String? unlockBadge;
}

/// Apariencia de las flashcards (todas con contraste alto).
enum CardStyle {
  ivory('Marfil'),
  parchment('Pergamino'),
  slate('Pizarra');

  const CardStyle(this.label);
  final String label;
}

/// Color de acento.
enum AccentColor {
  crimson('Carmesí', 0xFFA52A36),
  fire('Fuego', 0xFFF16A38),
  gold('Dorado', 0xFFE6B55A),
  forest('Bosque', 0xFF4F7A5E);

  const AccentColor(this.label, this.argb);
  final String label;
  final int argb;
}

/// Aspecto propio de un acompañante, elegido por el usuario. Todo es
/// opcional: lo que falte usa el diseño original de la app.
///
/// La imagen se guarda en la tabla `media`, que se sincroniza con la cuenta,
/// así que se ve en todos los dispositivos. Nunca se incluye en el código.
class CompanionLook {
  const CompanionLook({this.imageId, this.name, this.role, this.bio});

  /// Imagen (PNG, JPEG, GIF animado, WebP o BMP) en la tabla `media`.
  final String? imageId;
  final String? name;
  final String? role;
  final String? bio;

  static const maxName = 40;
  static const maxRole = 60;
  static const maxBio = 300;

  bool get isEmpty => imageId == null && name == null && role == null && bio == null;

  /// Copia con otra imagen (`null` vuelve al dibujo original).
  CompanionLook withImage(String? id) =>
      CompanionLook(imageId: id, name: name, role: role, bio: bio);

  Map<String, Object?> toJson() => {
        if (imageId != null) 'imageId': imageId,
        if (name != null) 'name': name,
        if (role != null) 'role': role,
        if (bio != null) 'bio': bio,
      };

  /// Lee un valor guardado; `null` si no es válido o está vacío.
  static CompanionLook? fromJson(Object? j) {
    if (j is! Map) return null;
    String? text(Object? v, int max) {
      final t = _optString(v, max: max)?.trim();
      return (t == null || t.isEmpty) ? null : t;
    }

    final look = CompanionLook(
      imageId: _optString(j['imageId'], max: 64),
      name: text(j['name'], maxName),
      role: text(j['role'], maxRole),
      bio: text(j['bio'], maxBio),
    );
    return look.isEmpty ? null : look;
  }

  @override
  bool operator ==(Object other) =>
      other is CompanionLook &&
      other.imageId == imageId &&
      other.name == name &&
      other.role == role &&
      other.bio == bio;

  @override
  int get hashCode => Object.hash(imageId, name, role, bio);
}

class PersonalizationPreferences {
  const PersonalizationPreferences({
    this.visualTheme = VisualTheme.district,
    this.background = SceneBackground.arena,
    this.customBackgroundId,
    this.avatar = 'emblem',
    this.customAvatarId,
    this.companion = 'lia',
    this.accent = AccentColor.crimson,
    this.heartStyle = HeartStyle.classic,
    this.motion = MotionLevel.full,
    this.particles = true,
    this.cardStyle = CardStyle.ivory,
    this.sidebarCollapsed = false,
    this.tributeName = 'Tributo',
    this.showGameElements = true,
    this.companionLooks = const {},
  });

  final VisualTheme visualTheme;
  final SceneBackground background;

  /// Imagen propia (tabla local `local_assets`), si [background] es `custom`.
  final String? customBackgroundId;

  /// Avatar: clave de un avatar incluido (`emblem`, `lia`, `teo`, `mara`) o
  /// `custom` con [customAvatarId].
  final String avatar;
  final String? customAvatarId;

  /// Personaje acompañante (`lia`, `teo`, `mara`).
  final String companion;
  final AccentColor accent;
  final HeartStyle heartStyle;
  final MotionLevel motion;

  /// Cenizas, brasas y destellos ambientales.
  final bool particles;
  final CardStyle cardStyle;
  final bool sidebarCollapsed;

  /// Cómo te saluda la app ("Buenas tardes, Tributo").
  final String tributeName;

  /// Mostrar XP, rangos y misiones en Inicio y en la barra superior. Con
  /// `false` se estudia en modo clásico sin elementos de juego a la vista
  /// (el historial y FSRS no cambian en ningún caso).
  final bool showGameElements;

  /// Aspecto propio de cada acompañante, por id (`lia`, `teo`, `mara`).
  final Map<String, CompanionLook> companionLooks;

  /// Máximo de acompañantes con aspecto propio que se leen de un ajuste.
  static const maxCompanionLooks = 20;

  /// Copia con el aspecto de [companionId] cambiado; `null` o vacío vuelve
  /// al diseño original.
  PersonalizationPreferences withCompanionLook(String companionId, CompanionLook? look) {
    final looks = Map<String, CompanionLook>.of(companionLooks);
    if (look == null || look.isEmpty) {
      looks.remove(companionId);
    } else {
      looks[companionId] = look;
    }
    return copyWith(companionLooks: Map.unmodifiable(looks));
  }

  /// Imágenes de la tabla `media` que usa la personalización. El recolector
  /// de imágenes sin usar no debe borrarlas.
  Set<String> get referencedMediaIds => {
        ?customAvatarId,
        ?customBackgroundId,
        for (final l in companionLooks.values)
          if (l.imageId != null) l.imageId!,
      };

  PersonalizationPreferences copyWith({
    VisualTheme? visualTheme,
    SceneBackground? background,
    String? customBackgroundId,
    String? avatar,
    String? customAvatarId,
    String? companion,
    AccentColor? accent,
    HeartStyle? heartStyle,
    MotionLevel? motion,
    bool? particles,
    CardStyle? cardStyle,
    bool? sidebarCollapsed,
    String? tributeName,
    bool? showGameElements,
    Map<String, CompanionLook>? companionLooks,
  }) =>
      PersonalizationPreferences(
        visualTheme: visualTheme ?? this.visualTheme,
        background: background ?? this.background,
        customBackgroundId: customBackgroundId ?? this.customBackgroundId,
        avatar: avatar ?? this.avatar,
        customAvatarId: customAvatarId ?? this.customAvatarId,
        companion: companion ?? this.companion,
        accent: accent ?? this.accent,
        heartStyle: heartStyle ?? this.heartStyle,
        motion: motion ?? this.motion,
        particles: particles ?? this.particles,
        cardStyle: cardStyle ?? this.cardStyle,
        sidebarCollapsed: sidebarCollapsed ?? this.sidebarCollapsed,
        tributeName: tributeName ?? this.tributeName,
        showGameElements: showGameElements ?? this.showGameElements,
        companionLooks: companionLooks ?? this.companionLooks,
      );

  Map<String, Object?> toJson() => {
        'visualTheme': visualTheme.name,
        'background': background.name,
        'customBackgroundId': customBackgroundId,
        'avatar': avatar,
        'customAvatarId': customAvatarId,
        'companion': companion,
        'accent': accent.name,
        'heartStyle': heartStyle.name,
        'motion': motion.name,
        'particles': particles,
        'cardStyle': cardStyle.name,
        'sidebarCollapsed': sidebarCollapsed,
        'tributeName': tributeName,
        'showGameElements': showGameElements,
        if (companionLooks.isNotEmpty)
          'companionLooks': {
            for (final e in companionLooks.entries) e.key: e.value.toJson(),
          },
      };

  @override
  bool operator ==(Object other) =>
      other is PersonalizationPreferences &&
      other.visualTheme == visualTheme &&
      other.background == background &&
      other.customBackgroundId == customBackgroundId &&
      other.avatar == avatar &&
      other.customAvatarId == customAvatarId &&
      other.companion == companion &&
      other.accent == accent &&
      other.heartStyle == heartStyle &&
      other.motion == motion &&
      other.particles == particles &&
      other.cardStyle == cardStyle &&
      other.sidebarCollapsed == sidebarCollapsed &&
      other.tributeName == tributeName &&
      other.showGameElements == showGameElements &&
      _sameLooks(other.companionLooks, companionLooks);

  static bool _sameLooks(Map<String, CompanionLook> a, Map<String, CompanionLook> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (final e in a.entries) {
      if (b[e.key] != e.value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
      visualTheme, background, customBackgroundId, avatar, customAvatarId, companion,
      accent, heartStyle, motion, particles, cardStyle, sidebarCollapsed, tributeName,
      showGameElements,
      Object.hashAllUnordered(
          companionLooks.entries.map((e) => Object.hash(e.key, e.value))));

  static PersonalizationPreferences fromJson(Map<String, Object?> j) {
    const d = PersonalizationPreferences();
    final name = _optString(j['tributeName'], max: 40)?.trim();
    return PersonalizationPreferences(
      visualTheme: _enumByName(VisualTheme.values, j['visualTheme'], d.visualTheme),
      background: _enumByName(SceneBackground.values, j['background'], d.background),
      customBackgroundId: _optString(j['customBackgroundId']),
      avatar: _optString(j['avatar'], max: 40) ?? d.avatar,
      customAvatarId: _optString(j['customAvatarId']),
      companion: _optString(j['companion'], max: 40) ?? d.companion,
      accent: _enumByName(AccentColor.values, j['accent'], d.accent),
      heartStyle: _enumByName(HeartStyle.values, j['heartStyle'], d.heartStyle),
      motion: _enumByName(MotionLevel.values, j['motion'], d.motion),
      particles: j['particles'] is bool ? j['particles']! as bool : d.particles,
      cardStyle: _enumByName(CardStyle.values, j['cardStyle'], d.cardStyle),
      sidebarCollapsed:
          j['sidebarCollapsed'] is bool ? j['sidebarCollapsed']! as bool : d.sidebarCollapsed,
      tributeName: (name == null || name.isEmpty) ? d.tributeName : name,
      showGameElements:
          j['showGameElements'] is bool ? j['showGameElements']! as bool : d.showGameElements,
      companionLooks: _readLooks(j['companionLooks']),
    );
  }

  static Map<String, CompanionLook> _readLooks(Object? raw) {
    if (raw is! Map) return const {};
    final out = <String, CompanionLook>{};
    for (final e in raw.entries) {
      if (out.length >= maxCompanionLooks) break;
      final key = e.key;
      if (key is! String || key.isEmpty || key.length > 40) continue;
      final look = CompanionLook.fromJson(e.value);
      if (look != null) out[key] = look;
    }
    return Map.unmodifiable(out);
  }
}

// ---------------------------------------------------------------- mazos

/// Materias con icono e ilustración propios (dibujados por código en la app).
enum DeckSubject {
  general('General', []),
  urgencias('Urgencias', ['urgencia', 'emergencia', 'trauma', 'reanimaci', 'triage', 'toxicolog']),
  cardiologia('Cardiología', ['cardio', 'corazon', 'corazón', 'ecg', 'electrocardio', 'arritmia']),
  neurologia('Neurología', ['neuro', 'cerebr', 'psiqui']),
  cirugia('Cirugía', ['cirug', 'quirurg', 'quirúrg', 'anestesi', 'ortoped', 'trauma']),
  farmacologia('Farmacología', ['farmac', 'fármac', 'medicament', 'antibiot', 'antibiót']),
  biologia('Biología', ['biolog', 'genet', 'genét', 'celul', 'célul', 'bioquim', 'bioquím', 'molecular']),
  anatomia('Anatomía', ['anatom', 'embriolog', 'fisiolog']),
  pediatria('Pediatría', ['pediatr', 'neonat']),
  ginecologia('Ginecología', ['gineco']),
  infectologia('Infectología', ['infecto', 'microbio', 'parasito', 'virolog', 'inmuno']),
  derecho('Derecho', ['derecho', 'legal', 'leyes', 'bioética', 'bioetica', 'jurídic', 'juridic']),
  idiomas('Idiomas', ['ingl', 'english', 'idioma', 'vocab', 'franc', 'alem']),
  // Añadidas con los medallones del dueño (dic 2026). Van al final para no
  // cambiar el orden de las que ya existían.
  fisiopatologia('Fisiopatología', ['fisiopat']),
  histologia('Histología', ['histolog']),
  medicinaInterna('Medicina interna', ['medicina interna', 'internist']),
  obstetricia('Obstetricia', ['obstet', 'embaraz', 'puerper', 'perinat']);

  const DeckSubject(this.label, this.keywords);
  final String label;
  final List<String> keywords;

  /// Elige una materia a partir del nombre del mazo (sin acentos ni mayúsculas
  /// importantes). `general` si no reconoce nada.
  static DeckSubject guess(String deckName) {
    final n = deckName.toLowerCase();
    for (final s in values) {
      for (final k in s.keywords) {
        if (n.contains(k)) return s;
      }
    }
    return general;
  }

  static DeckSubject? fromName(Object? name) {
    for (final v in values) {
      if (v.name == name) return v;
    }
    return null;
  }
}

/// Aspecto elegido para cada mazo (id → materia). Los mazos sin entrada usan
/// [DeckSubject.guess] con su nombre.
class DeckVisuals {
  const DeckVisuals([this.subjects = const {}, this.favorites = const {}]);

  final Map<String, DeckSubject> subjects;

  /// Mazos marcados con estrella (salen primero en la lista de Mazos).
  final Set<String> favorites;

  DeckSubject subjectFor(String deckId, String deckName) =>
      subjects[deckId] ?? DeckSubject.guess(deckName);

  bool isFavorite(String deckId) => favorites.contains(deckId);

  DeckVisuals withSubject(String deckId, DeckSubject? subject) {
    final m = Map<String, DeckSubject>.of(subjects);
    if (subject == null) {
      m.remove(deckId);
    } else {
      m[deckId] = subject;
    }
    return DeckVisuals(m, favorites);
  }

  DeckVisuals withFavorite(String deckId, bool favorite) {
    final f = Set<String>.of(favorites);
    if (favorite) {
      f.add(deckId);
    } else {
      f.remove(deckId);
    }
    return DeckVisuals(subjects, f);
  }

  Map<String, Object?> toJson() => {
        'subjects': {for (final e in subjects.entries) e.key: e.value.name},
        if (favorites.isNotEmpty) 'favorites': (favorites.toList()..sort()),
      };

  static DeckVisuals fromJson(Map<String, Object?> j) {
    final raw = j['subjects'];
    final m = <String, DeckSubject>{};
    if (raw is Map) {
      raw.forEach((k, v) {
        final s = DeckSubject.fromName(v);
        if (k is String && s != null) m[k] = s;
      });
    }
    final rawFav = j['favorites'];
    final f = <String>{
      if (rawFav is List)
        for (final id in rawFav)
          if (id is String && id.isNotEmpty) id,
    };
    return DeckVisuals(m, f);
  }
}

// ---------------------------------------------------------------- música

/// Repetición del reproductor. (No se llama `RepeatMode` porque Flutter ya
/// tiene una clase con ese nombre y chocarían.)
enum MusicRepeatMode {
  off('Sin repetición'),
  all('Repetir lista'),
  one('Repetir pista');

  const MusicRepeatMode(this.label);
  final String label;
}

/// Categorías del reproductor.
enum MusicCategory {
  anthem('Himno de Panem'),
  lofi('Lo-fi para estudiar'),
  mine('Mis pistas');

  const MusicCategory(this.label);
  final String label;

  static MusicCategory fromName(Object? n, [MusicCategory fallback = mine]) =>
      _enumByName(values, n, fallback);
}

class Playlist {
  const Playlist({required this.id, required this.name, this.trackIds = const []});

  final String id;
  final String name;

  /// Identificadores de pista: `builtin:<clave>` o el id de `local_assets`.
  final List<String> trackIds;

  Playlist copyWith({String? name, List<String>? trackIds}) =>
      Playlist(id: id, name: name ?? this.name, trackIds: trackIds ?? this.trackIds);

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'trackIds': trackIds};

  static Playlist? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = _optString(raw['id'], max: 64);
    final name = _optString(raw['name'], max: 80);
    if (id == null || name == null) return null;
    final ids = raw['trackIds'];
    return Playlist(
      id: id,
      name: name,
      trackIds: [
        if (ids is List)
          for (final t in ids.take(500))
            if (t is String && t.isNotEmpty) t,
      ],
    );
  }
}

class MusicPreferences {
  const MusicPreferences({
    this.musicVolume = 0.6,
    this.sfxVolume = 0.7,
    this.muted = false,
    this.shuffle = false,
    this.repeat = MusicRepeatMode.all,
    this.lastTrackId,
    this.lastSource = 'lofi',
    this.playlists = const [],
    this.favorites = const [],
    this.gameSounds = true,
  });

  final double musicVolume;
  final double sfxVolume;
  final bool muted;
  final bool shuffle;
  final MusicRepeatMode repeat;

  /// Última pista elegida (se recuerda, pero nunca se reproduce sola: los
  /// navegadores exigen un gesto del usuario).
  final String? lastTrackId;

  /// Origen de la cola: `anthem`, `lofi`, `mine`, `favorites` o `playlist:<id>`.
  final String lastSource;
  final List<Playlist> playlists;
  final List<String> favorites;

  /// Efectos de sonido del juego (curación, daño, victoria…).
  final bool gameSounds;

  MusicPreferences copyWith({
    double? musicVolume,
    double? sfxVolume,
    bool? muted,
    bool? shuffle,
    MusicRepeatMode? repeat,
    String? lastTrackId,
    String? lastSource,
    List<Playlist>? playlists,
    List<String>? favorites,
    bool? gameSounds,
  }) =>
      MusicPreferences(
        musicVolume: musicVolume ?? this.musicVolume,
        sfxVolume: sfxVolume ?? this.sfxVolume,
        muted: muted ?? this.muted,
        shuffle: shuffle ?? this.shuffle,
        repeat: repeat ?? this.repeat,
        lastTrackId: lastTrackId ?? this.lastTrackId,
        lastSource: lastSource ?? this.lastSource,
        playlists: playlists ?? this.playlists,
        favorites: favorites ?? this.favorites,
        gameSounds: gameSounds ?? this.gameSounds,
      );

  Map<String, Object?> toJson() => {
        'musicVolume': musicVolume,
        'sfxVolume': sfxVolume,
        'muted': muted,
        'shuffle': shuffle,
        'repeat': repeat.name,
        'lastTrackId': lastTrackId,
        'lastSource': lastSource,
        'playlists': [for (final p in playlists) p.toJson()],
        'favorites': favorites,
        'gameSounds': gameSounds,
      };

  static MusicPreferences fromJson(Map<String, Object?> j) {
    const d = MusicPreferences();
    final pls = j['playlists'];
    final favs = j['favorites'];
    return MusicPreferences(
      musicVolume: _unit(j['musicVolume'], d.musicVolume),
      sfxVolume: _unit(j['sfxVolume'], d.sfxVolume),
      muted: j['muted'] is bool ? j['muted']! as bool : d.muted,
      shuffle: j['shuffle'] is bool ? j['shuffle']! as bool : d.shuffle,
      repeat: _enumByName(MusicRepeatMode.values, j['repeat'], d.repeat),
      lastTrackId: _optString(j['lastTrackId']),
      lastSource: _optString(j['lastSource'], max: 80) ?? d.lastSource,
      playlists: [
        if (pls is List)
          for (final p in pls.take(100))
            if (Playlist.fromJson(p) case final pl?) pl,
      ],
      favorites: [
        if (favs is List)
          for (final f in favs.take(1000))
            if (f is String && f.isNotEmpty) f,
      ],
      gameSounds: j['gameSounds'] is bool ? j['gameSounds']! as bool : d.gameSounds,
    );
  }
}
