/// Datos narrativos de los tres personajes de la Academia para la pantalla
/// de Personajes. Los atributos son narrativos: no miden nada ni dan
/// ventajas de estudio.
class CharacterProfile {
  const CharacterProfile({required this.attributes});

  /// Atributos narrativos, del principal al último.
  final List<String> attributes;

  /// Los dos atributos principales (los de la tarjeta).
  List<String> get cardAttributes => attributes.take(2).toList();
}

const _profiles = <String, CharacterProfile>{
  'jei': CharacterProfile(
    attributes: ['Estrategia', 'Ambición', 'Inteligencia social', 'Elegancia', 'Determinación'],
  ),
  'h': CharacterProfile(
    attributes: ['Liderazgo', 'Disciplina', 'Inteligencia estratégica', 'Determinación', 'Autoridad'],
  ),
  'adam': CharacterProfile(
    attributes: ['Astucia', 'Confianza', 'Adaptabilidad', 'Carisma', 'Inteligencia'],
  ),
};

/// Perfil narrativo del personaje; vacío si no lo conoce.
CharacterProfile characterProfileOf(String id) => _profiles[id] ?? const CharacterProfile(attributes: []);

/// Párrafos de una biografía (separados por línea en blanco).
List<String> characterParagraphs(String bio) =>
    bio.split(RegExp(r'\n\s*\n')).map((p) => p.trim()).where((p) => p.isNotEmpty).toList();

/// Introducción breve: el primer párrafo de la biografía real. La biografía
/// completa nunca se recorta ni se reemplaza: se lee en «Leer expediente
/// completo».
String characterIntro(String bio) {
  final all = characterParagraphs(bio);
  return all.isEmpty ? bio : all.first;
}
