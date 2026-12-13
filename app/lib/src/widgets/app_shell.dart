import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../district/district_providers.dart';
import '../district/district_theme.dart';
import '../district/emblem.dart';
import '../district/motion.dart';
import '../district/particles.dart';
import '../home/home_desktop.dart' show homeDesktopMinWidth;
import '../input/pad_guide.dart';
import '../input/pad_scope.dart';
import '../music/music_widgets.dart';

class _Dest {
  const _Dest(this.label, this.icon, this.selectedIcon, this.hint);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String hint;
}

/// Secciones en el mismo orden que las ramas del router.
const _destinations = [
  _Dest('Inicio', Icons.home_outlined, Icons.home_rounded, 'Panel principal'),
  _Dest('Mazos', Icons.style_outlined, Icons.style_rounded, 'Mazos y submazos'),
  _Dest('Exámenes', Icons.event_note_outlined, Icons.event_note_rounded, 'Plan diario por examen'),
  _Dest('Explorar', Icons.explore_outlined, Icons.explore_rounded, 'Buscar y editar tarjetas'),
  _Dest('Estadísticas', Icons.insights_outlined, Icons.insights_rounded, 'Tu progreso real'),
  _Dest('Progreso', Icons.military_tech_outlined, Icons.military_tech_rounded, 'Rango, misiones y atributos'),
  _Dest('Personajes', Icons.groups_2_outlined, Icons.groups_2_rounded, 'Acompañantes de estudio'),
  _Dest('Música', Icons.library_music_outlined, Icons.library_music_rounded, 'Himno y Lo-fi'),
  _Dest('Ajustes', Icons.settings_outlined, Icons.settings_rounded, 'Ajustes y personalización'),
];

const _digits = [
  LogicalKeyboardKey.digit1,
  LogicalKeyboardKey.digit2,
  LogicalKeyboardKey.digit3,
  LogicalKeyboardKey.digit4,
  LogicalKeyboardKey.digit5,
  LogicalKeyboardKey.digit6,
  LogicalKeyboardKey.digit7,
  LogicalKeyboardKey.digit8,
  LogicalKeyboardKey.digit9,
];

/// En el teléfono, la barra inferior muestra estas secciones; el resto va en "Más".
const _phonePrimary = [0, 1, 3, 7];

/// Estructura principal adaptable:
///  * < 600 px (teléfonos): barra inferior con "Más";
///  * 600–1099 px (tabletas): menú lateral contraído (solo iconos);
///  * ≥ 1100 px (escritorio/web): menú lateral completo y contraíble.
/// Atajos: Ctrl/⌘+N nueva tarjeta, Ctrl/⌘+1…9 cambiar de sección.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> with SingleTickerProviderStateMixin {
  late final AnimationController _enter =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 320), value: 1);
  int _lastIndex = 0;
  final _contentKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    // Mando: L1/R1 cambian de sección y Options abre el menú de secciones.
    PadScope.instance
      ..tabHandler = _padTab
      ..menuHandler = _padMenu
      ..contentContext = () => _contentKey.currentContext;
  }

  void _padTab(int delta) {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final current = widget.navigationShell.currentIndex;
    final target = (current + delta).clamp(0, _destinations.length - 1).toInt();
    if (target == current) return;
    _go(target);
    PadScope.instance.sectionChanged();
  }

  void _padMenu() {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final current = widget.navigationShell.currentIndex;
    showDialog<void>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Ir a…'),
        children: [
          for (var i = 0; i < _destinations.length; i++)
            ListTile(
              autofocus: i == current,
              leading: Icon(_destinations[i].selectedIcon),
              title: Text(_destinations[i].label),
              subtitle: Text(_destinations[i].hint),
              selected: i == current,
              onTap: () {
                Navigator.pop(ctx);
                _go(i);
                PadScope.instance.sectionChanged();
              },
            ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.sports_esports_outlined),
            title: const Text('Guía del mando'),
            onTap: () {
              Navigator.pop(ctx);
              PadGuide.toggle(context);
            },
          ),
        ],
      ),
    );
  }

  @override
  void didUpdateWidget(AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    final index = widget.navigationShell.currentIndex;
    if (index != _lastIndex) {
      _lastIndex = index;
      if (MotionScope.functional(context)) _enter.forward(from: 0);
    }
  }

  @override
  void dispose() {
    final pad = PadScope.instance;
    if (pad.tabHandler == _padTab) pad.tabHandler = null;
    if (pad.menuHandler == _padMenu) pad.menuHandler = null;
    pad.contentContext = null;
    _enter.dispose();
    super.dispose();
  }

  void _go(int index) {
    widget.navigationShell.goBranch(index, initialLocation: index == widget.navigationShell.currentIndex);
  }

  void _showMore() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < _destinations.length; i++)
            if (!_phonePrimary.contains(i))
              ListTile(
                leading: Icon(_destinations[i].selectedIcon),
                title: Text(_destinations[i].label),
                subtitle: Text(_destinations[i].hint),
                selected: widget.navigationShell.currentIndex == i,
                onTap: () {
                  Navigator.pop(ctx);
                  _go(i);
                },
              ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final index = widget.navigationShell.currentIndex;
    final width = MediaQuery.sizeOf(context).width;
    final c = DistrictColors.of(context);
    final collapsedPref = ref.watch(personalizationProvider.select((a) => a.value?.sidebarCollapsed ?? false));
    final shortcuts = <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.keyN, control: true): () => context.push('/nota/nueva'),
      const SingleActivator(LogicalKeyboardKey.keyN, meta: true): () => context.push('/nota/nueva'),
      for (var i = 0; i < _digits.length; i++) ...{
        SingleActivator(_digits[i], control: true): () => _go(i),
        SingleActivator(_digits[i], meta: true): () => _go(i),
      },
    };

    final content = FadeTransition(
      opacity: CurvedAnimation(parent: _enter, curve: Curves.easeOut),
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.015), end: Offset.zero)
            .animate(CurvedAnimation(parent: _enter, curve: Curves.easeOutCubic)),
        child: KeyedSubtree(key: _contentKey, child: widget.navigationShell),
      ),
    );
    // En Inicio de escritorio el reproductor va en la barra lateral; en
    // teléfono y en Personajes no se muestra.
    final showMini = (index != 0 || width >= homeDesktopMinWidth) && index != 6;

    final Widget body;
    if (width < 600) {
      final primaryIndex = _phonePrimary.indexOf(index);
      body = Scaffold(
        backgroundColor: c.background,
        body: Column(children: [
          Expanded(child: content),
          if (showMini)
            const Padding(padding: EdgeInsets.fromLTRB(8, 4, 8, 4), child: MiniPlayer()),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: primaryIndex < 0 ? _phonePrimary.length : primaryIndex,
          onDestinationSelected: (i) => i == _phonePrimary.length ? _showMore() : _go(_phonePrimary[i]),
          labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
          backgroundColor: c.cinematic ? const Color(0xFF101319) : null,
          indicatorColor: c.cinematic ? c.accent.withValues(alpha: 0.35) : null,
          destinations: [
            for (final i in _phonePrimary)
              NavigationDestination(
                icon: Icon(_destinations[i].icon),
                selectedIcon: Icon(_destinations[i].selectedIcon),
                label: _destinations[i].label,
              ),
            const NavigationDestination(icon: Icon(Icons.more_horiz_rounded), label: 'Más'),
          ],
        ),
      );
    } else {
      final collapsed = width < 1100 || collapsedPref;
      body = Scaffold(
        backgroundColor: c.background,
        body: Row(children: [
          _Sidebar(
            index: index,
            collapsed: collapsed,
            canExpand: width >= 1100,
            onSelect: _go,
            showMini: showMini,
          ),
          Expanded(child: _ShellBackdrop(child: content)),
        ]),
      );
    }
    return CallbackShortcuts(bindings: shortcuts, child: Focus(autofocus: true, skipTraversal: true, child: body));
  }
}

/// Fondo sutil de las secciones (no compite con el contenido).
class _ShellBackdrop extends StatelessWidget {
  const _ShellBackdrop({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    if (!c.cinematic) return child;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0.9, -1.1),
          radius: 1.4,
          colors: [Color(0xFF2A1A1F), DistrictPalette.carbon],
        ),
      ),
      child: child,
    );
  }
}

class _Sidebar extends ConsumerWidget {
  const _Sidebar({
    required this.index,
    required this.collapsed,
    required this.canExpand,
    required this.onSelect,
    required this.showMini,
  });

  final int index;
  final bool collapsed;
  final bool canExpand;
  final ValueChanged<int> onSelect;
  final bool showMini;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final w = collapsed ? 84.0 : 236.0;
    return AnimatedContainer(
      duration: MotionScope.duration(context, const Duration(milliseconds: 240)),
      curve: Curves.easeOutCubic,
      width: w,
      decoration: BoxDecoration(
        gradient: c.cinematic
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF14171F), Color(0xFF0E1015)],
              )
            : null,
        color: c.cinematic ? null : Theme.of(context).colorScheme.surfaceContainerLow,
        border: Border(right: BorderSide(color: c.gold.withValues(alpha: c.cinematic ? 0.22 : 0.0))),
      ),
      child: SafeArea(
        right: false,
        child: Stack(children: [
          if (c.cinematic && !collapsed)
            Positioned(
              left: -30,
              right: -30,
              bottom: 60,
              height: 230,
              child: IgnorePointer(
                child: Opacity(
                  opacity: 0.12,
                  child: CustomPaint(painter: EmblemPainter(color: c.gold, glow: false)),
                ),
              ),
            ),
          if (c.cinematic)
            const Positioned(left: 0, right: 0, bottom: 0, height: 240, child: EmberField(embers: 6, ash: 4, intensity: 0.6)),
          Column(children: [
            const SizedBox(height: 14),
            _Brand(collapsed: collapsed),
            const SizedBox(height: 14),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: collapsed ? 14 : 16),
              child: Tooltip(
                message: 'Nueva tarjeta (Ctrl+N)',
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(42),
                    backgroundColor: c.crimson,
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: () => context.push('/nota/nueva'),
                  icon: const Icon(Icons.add_rounded),
                  label: collapsed ? const SizedBox.shrink() : const Text('Nueva tarjeta'),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView(
                padding: EdgeInsets.symmetric(horizontal: collapsed ? 10 : 12, vertical: 4),
                children: [
                  for (var i = 0; i < _destinations.length; i++)
                    _NavItem(
                      dest: _destinations[i],
                      selected: i == index,
                      collapsed: collapsed,
                      shortcut: 'Ctrl+${i + 1}',
                      onTap: () => onSelect(i),
                    ),
                ],
              ),
            ),
            if (showMini && !collapsed)
              const Padding(padding: EdgeInsets.fromLTRB(10, 0, 10, 8), child: MiniPlayer(vertical: true)),
            if (canExpand)
              IconButton(
                tooltip: collapsed ? 'Expandir menú' : 'Contraer menú',
                icon: Icon(collapsed ? Icons.keyboard_double_arrow_right_rounded : Icons.keyboard_double_arrow_left_rounded),
                onPressed: () => updatePersonalization(ref, (p) => p.copyWith(sidebarCollapsed: !collapsed)),
              ),
            const SizedBox(height: 8),
          ]),
        ]),
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({required this.collapsed});
  final bool collapsed;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    if (collapsed) return const DistrictEmblem(size: 48);
    return Column(children: [
      const DistrictEmblem(size: 64),
      const SizedBox(height: 6),
      Text('REPASA', style: displayFont(size: 26, weight: 800, color: c.cinematic ? c.gold : c.accent, spacing: 3)),
      const SizedBox(height: 2),
      Text('ACADEMIA DEL DISTRITO',
          style: displayFont(size: 10.5, weight: 600, color: c.muted, spacing: 1.6)),
    ]);
  }
}

class _NavItem extends StatefulWidget {
  const _NavItem({
    required this.dest,
    required this.selected,
    required this.collapsed,
    required this.shortcut,
    required this.onTap,
  });

  final _Dest dest;
  final bool selected;
  final bool collapsed;
  final String shortcut;
  final VoidCallback onTap;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final sel = widget.selected;
    final glow = sel ? (c.cinematic ? c.crimson : c.accent) : c.gold;
    final item = FocusableActionDetector(
      mouseCursor: SystemMouseCursors.click,
      onShowHoverHighlight: (value) => setState(() => _hover = value),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onTap();
            return null;
          },
        ),
      },
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: EdgeInsets.symmetric(horizontal: widget.collapsed ? 0 : 14, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: sel
                ? LinearGradient(colors: [glow.withValues(alpha: 0.35), glow.withValues(alpha: 0.08)])
                : (_hover ? LinearGradient(colors: [Colors.white.withValues(alpha: 0.08), Colors.transparent]) : null),
            border: Border.all(
              color: sel ? glow : (_hover ? c.gold.withValues(alpha: 0.35) : Colors.transparent),
              width: sel ? 1.6 : 1,
            ),
            boxShadow: [if (sel) BoxShadow(color: glow.withValues(alpha: 0.45), blurRadius: 14, spreadRadius: -2)],
          ),
          child: Row(
            mainAxisAlignment: widget.collapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              AnimatedScale(
                scale: _hover && !sel ? 1.12 : 1,
                duration: const Duration(milliseconds: 160),
                child: Icon(sel ? widget.dest.selectedIcon : widget.dest.icon,
                    color: sel ? (c.cinematic ? c.gold : c.accent) : c.text.withValues(alpha: 0.85)),
              ),
              if (!widget.collapsed) ...[
                const SizedBox(width: 14),
                Expanded(
                  child: Text(widget.dest.label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.text,
                        fontWeight: sel ? FontWeight.w800 : FontWeight.w500,
                        fontSize: 14.5,
                      )),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return Semantics(
      selected: sel,
      button: true,
      label: widget.dest.label,
      child: Tooltip(
        message: '${widget.dest.label} · ${widget.dest.hint} (${widget.shortcut})',
        waitDuration: const Duration(milliseconds: 600),
        child: item,
      ),
    );
  }
}
