import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/companion_editor.dart';
import '../district/companion_voice.dart';
import '../district/companions.dart';
import '../district/district_providers.dart';
import '../district/district_theme.dart';
import '../district/motion.dart';
import '../district/player_status.dart';
import '../home/home_kit.dart';
import '../state/providers.dart';
import '../survival/survival_providers.dart';
import 'bond_providers.dart';
import 'character_benefits_panel.dart';
import 'character_bond_panel.dart';
import 'character_carousel.dart';
import 'character_details_panel.dart';
import 'character_dialogue_panel.dart';
import 'character_kit.dart';
import 'character_section_tabs.dart';
import 'character_selection_card.dart';

/// Subtítulo oficial de la pantalla.
const characterScreenSubtitle = 'Miembros de la Academia del Distrito. Elige a tu acompañante, '
    'fortalece tu vínculo y descubre nuevas interacciones a lo largo de tu formación médica.';

/// Personajes de la Academia: elegir acompañante, consultar sus expedientes
/// y probar sus reacciones.
///
/// Ver un expediente (inspeccionar) no cambia el acompañante: solo el botón
/// «Elegir acompañante» lo hace. El acompañante sale siempre de
/// [companionProvider], la misma fuente que usa el resto de la app.
class CharacterSelectionScreen extends ConsumerStatefulWidget {
  const CharacterSelectionScreen({super.key});

  @override
  ConsumerState<CharacterSelectionScreen> createState() => _CharacterSelectionScreenState();
}

class _CharacterSelectionScreenState extends ConsumerState<CharacterSelectionScreen> {
  /// Personaje cuyo expediente se ve; `null` es el acompañante actual.
  String? _inspectedId;
  CharacterTab _tab = CharacterTab.academia;

  CompanionExpression _expr = CompanionExpression.welcome;
  int _serial = 0;

  /// Frases ya dichas en la prueba (los personajes con voz propia no repiten
  /// las recientes).
  final _memory = MentorMemory();
  String? _line;
  String? _lineFor;

  void _inspect(String id) => setState(() => _inspectedId = id);

  void _choose(CompanionSpec s) {
    setState(() => _inspectedId = s.id);
    unawaited(updatePersonalization(ref, (p) => p.copyWith(companion: s.id)));
  }

  void _try(CompanionSpec spec, CharacterEvent event) => setState(() {
        _expr = event.expression;
        _serial++;
        if (hasOwnVoice(spec)) {
          final look = ref.read(personalizationProvider).value ?? const PersonalizationPreferences();
          _line = reactionLineFor(spec, event.expression, _memory, tribute: look.tributeName);
          _lineFor = spec.id;
        }
      });

  @override
  Widget build(BuildContext context) {
    final current = ref.watch(companionProvider);
    final companions = ref.watch(companionsProvider);
    final inspected = companionById(companions, _inspectedId ?? current.id);
    final time = homeTimeFor(DateTime.now());
    return HomePrecache(
      assets: [homeBackdropAsset(time)],
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(fit: StackFit.expand, children: [
          HomeBackdrop(time: time),
          LayoutBuilder(builder: (context, box) {
            final w = box.maxWidth;
            final wide = w >= 1000;
            final phone = w < 560;
            final side = phone ? 12.0 : (wide ? 28.0 : 20.0);
            return FocusTraversalGroup(
              policy: ReadingOrderTraversalPolicy(),
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(side, phone ? 10 : 18, side, 96),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1560),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      _Header(compactHud: !wide, narrow: w < 720),
                      const SizedBox(height: 16),
                      CharacterSectionTabs(
                        tabs: _tabs,
                        selected: _tab,
                        onSelected: (t) => setState(() => _tab = t),
                      ),
                      const SizedBox(height: 16),
                      AnimatedSwitcher(
                        duration: MotionScope.duration(context, const Duration(milliseconds: 220)),
                        layoutBuilder: (cur, prev) => Stack(
                          alignment: Alignment.topCenter,
                          fit: StackFit.passthrough,
                          children: [...prev, if (cur != null) cur],
                        ),
                        child: KeyedSubtree(
                          key: ValueKey(_tab),
                          child: switch (_tab) {
                            CharacterTab.academia => _academia(
                                companions: companions,
                                current: current,
                                inspected: inspected,
                                wide: wide,
                                phone: phone,
                                width: w,
                              ),
                            CharacterTab.vinculo => CharacterBondPanel(
                                spec: inspected,
                                companions: companions,
                                active: inspected.id == current.id,
                                onPick: _inspect,
                              ),
                            CharacterTab.dialogos => _dialogos(companions, inspected),
                            CharacterTab.beneficios => CharacterBenefitsPanel(
                                spec: inspected,
                                companions: companions,
                                onPick: _inspect,
                              ),
                          },
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            );
          }),
        ]),
      ),
    );
  }

  /// Secciones con contenido real, en este orden.
  static const _tabs = CharacterTab.values;

  static const _carouselFraction = 0.66;

  /// Alto de las páginas del carrusel: la ilustración (de proporción fija)
  /// más el espacio que necesitan atributos, frase y botón, con margen para
  /// letra grande.
  double _carouselHeight(double viewport) {
    final cardW = viewport * _carouselFraction - 12;
    final art = (cardW - 6) / characterCardArtAspect;
    final scale = math.max(1.0, MediaQuery.textScalerOf(context).scale(10) / 10);
    return 6 + art + 236 * scale;
  }

  // ------------------------------------------------------------ Academia

  Widget _academia({
    required List<CompanionSpec> companions,
    required CompanionSpec current,
    required CompanionSpec inspected,
    required bool wide,
    required bool phone,
    required double width,
  }) {
    final levels = ref.watch(bondLevelsProvider);
    CharacterSelectionCard cardFor(CompanionSpec s) => CharacterSelectionCard(
          spec: s,
          bondLevel: levels[s.id] ?? BondLevel.recognition,
          inspected: s.id == inspected.id,
          active: s.id == current.id,
          onInspect: () => _inspect(s.id),
          onChoose: () => _choose(s),
        );

    // Las tres con el mismo ancho y el mismo alto. En el teléfono van en un
    // carrusel (la del centro es la que se ve) y el expediente queda debajo.
    final Widget cards = phone
        ? CharacterCarousel(
            count: companions.length,
            index: companions.indexWhere((s) => s.id == inspected.id),
            onIndex: (i) => _inspect(companions[i].id),
            height: _carouselHeight(width - 24),
            fraction: _carouselFraction,
            itemBuilder: (context, i) => cardFor(companions[i]),
          )
        : IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < companions.length; i++) ...[
                if (i > 0) SizedBox(width: wide ? 12 : 14),
                Expanded(child: cardFor(companions[i])),
              ],
            ]),
          );

    const toggle = _ShowCharacterToggle();

    final details = AnimatedSwitcher(
      duration: MotionScope.duration(context, const Duration(milliseconds: 260)),
      layoutBuilder: (cur, prev) => Stack(
        alignment: Alignment.topCenter,
        fit: StackFit.passthrough,
        children: [...prev, if (cur != null) cur],
      ),
      child: CharacterDetailsPanel(
        key: ValueKey('expediente-${inspected.id}'),
        spec: inspected,
        active: inspected.id == current.id,
        onChoose: () => _choose(inspected),
        onTryReactions: () => setState(() => _tab = CharacterTab.dialogos),
        onCustomize: () => showCompanionEditor(context, inspected.id),
        onChangeImage: () => showCompanionEditor(context, inspected.id, pickImageFirst: true),
      ),
    );

    if (wide) {
      // Centro ~55 % (tarjetas) y derecha ~45 % (expediente); en pantallas
      // medianas las tarjetas ceden algo de espacio al expediente.
      final cardsFlex = width >= 1300 ? 11 : 12;
      final detailsFlex = width >= 1300 ? 9 : 8;
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          flex: cardsFlex,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [cards, const SizedBox(height: 14), toggle]),
        ),
        const SizedBox(width: 18),
        Expanded(flex: detailsFlex, child: details),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      cards,
      const SizedBox(height: 14),
      details,
      const SizedBox(height: 14),
      toggle,
    ]);
  }

  // ------------------------------------------------------------ Diálogos

  Widget _dialogos(List<CompanionSpec> companions, CompanionSpec spec) {
    final look = personalizationOf(ref);
    // Con voz propia, la frase elegida al probar (o su bienvenida si aún no
    // se ha probado nada con este personaje).
    final ownVoice = hasOwnVoice(spec);
    final fresh = !ownVoice || _lineFor == spec.id;
    final expr = fresh ? _expr : CompanionExpression.welcome;
    final message = !ownVoice
        ? companionLine(_expr, tribute: look.tributeName)
        : fresh
            ? _line!
            : ref.watch(companionWelcomeProvider(spec.id))?.text ?? companionLine(_expr, tribute: look.tributeName);
    return CharacterDialoguePanel(
      spec: spec,
      companions: companions,
      expression: expr,
      message: message,
      serial: _serial,
      onTry: (e) => _try(spec, e),
      onPick: _inspect,
    );
  }
}

/// Cabecera: «PERSONAJES» con laureles, el subtítulo y el estado del jugador.
class _Header extends StatelessWidget {
  const _Header({required this.compactHud, required this.narrow});

  final bool compactHud;
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final title = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisSize: MainAxisSize.min, children: [
        CharacterLaurel(width: narrow ? 56 : 84, height: narrow ? 22 : 30),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            'PERSONAJES',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: displayFont(size: narrow ? 26 : 36, color: c.gold, spacing: 3),
          ),
        ),
        const SizedBox(width: 10),
        CharacterLaurel(mirror: true, width: narrow ? 56 : 84, height: narrow ? 22 : 30),
      ]),
      const SizedBox(height: 8),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Text(
          characterScreenSubtitle,
          style: TextStyle(fontSize: narrow ? 13 : 14.5, height: 1.4, color: const Color(0xFFE6DFD0)),
        ),
      ),
    ]);
    if (narrow) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Align(alignment: Alignment.centerRight, child: PlayerStatusBar(compact: compactHud)),
        const SizedBox(height: 10),
        title,
      ]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: title),
      const SizedBox(width: 16),
      Flexible(child: PlayerStatusBar(compact: compactHud)),
    ]);
  }
}

/// Interruptor «Mostrar personaje» (en el inicio y al responder).
class _ShowCharacterToggle extends ConsumerWidget {
  const _ShowCharacterToggle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final game = ref.watch(gamePrefsProvider).value ?? const GamePreferences();
    return DecoratedBox(
      decoration: characterPanelDecoration(context, bevel: 14),
      child: SwitchListTile(
        title: const Text('Mostrar personaje'),
        subtitle: const Text('En el inicio y al responder. Nunca tapa preguntas, respuestas ni botones.'),
        value: game.showCharacter,
        onChanged: (v) {
          final db = ref.read(databaseProvider);
          unawaited(db.survival.savePreferences(game.copyWith(showCharacter: v)));
        },
      ),
    );
  }
}
