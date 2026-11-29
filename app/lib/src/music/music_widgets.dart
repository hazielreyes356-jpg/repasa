import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/components.dart';
import '../district/district_theme.dart';
import '../district/emblem.dart';
import '../district/motion.dart';
import 'music_controller.dart';
import 'music_import.dart';

String fmtDuration(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

/// Portada original dibujada por código para cada pista.
class TrackCover extends StatelessWidget {
  const TrackCover({super.key, required this.track, this.size = 56});

  final MusicTrack? track;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = track;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.18),
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _CoverPainter(
            category: t?.category ?? MusicCategory.lofi,
            seed: (t?.id.hashCode ?? 7) & 0x7fffffff,
          ),
        ),
      ),
    );
  }
}

class _CoverPainter extends CustomPainter {
  const _CoverPainter({required this.category, required this.seed});

  final MusicCategory category;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final s = size.width;
    if (category == MusicCategory.anthem) {
      canvas.drawRect(
          r,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF6E1520), DistrictPalette.crimson, Color(0xFF2A0A10)],
            ).createShader(r));
      // Estandarte con el emblema de la Academia.
      final banner = Path()
        ..moveTo(s * 0.28, s * 0.08)
        ..lineTo(s * 0.72, s * 0.08)
        ..lineTo(s * 0.72, s * 0.86)
        ..lineTo(s * 0.5, s * 0.74)
        ..lineTo(s * 0.28, s * 0.86)
        ..close();
      canvas.drawPath(banner, Paint()..color = const Color(0x33000000));
      canvas.save();
      canvas.translate(s * 0.2, s * 0.14);
      const EmblemPainter(glow: false).paint(canvas, Size(s * 0.6, s * 0.6));
      canvas.restore();
      return;
    }
    final rng = math.Random(seed);
    final hues = [
      const Color(0xFF2B2F4A),
      const Color(0xFF3A2A3E),
      const Color(0xFF203A3A),
      const Color(0xFF3B2E24),
      const Color(0xFF2A3346),
    ];
    final base = hues[seed % hues.length];
    canvas.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(base, Colors.white, 0.08)!, base, Color.lerp(base, Colors.black, 0.5)!],
          ).createShader(r));
    // Ventana nocturna con lluvia, vela y libros (escena de estudio).
    final win = Rect.fromLTWH(s * 0.18, s * 0.12, s * 0.64, s * 0.5);
    canvas.drawRRect(RRect.fromRectAndRadius(win, Radius.circular(s * 0.04)),
        Paint()..color = const Color(0xFF0E1320));
    final moon = Offset(win.left + win.width * (0.3 + rng.nextDouble() * 0.4), win.top + win.height * 0.3);
    canvas.drawCircle(moon, s * 0.06, Paint()..color = const Color(0xFFF2EDE2).withValues(alpha: 0.85));
    final rain = Paint()
      ..color = const Color(0x55B8C8E8)
      ..strokeWidth = math.max(0.8, s * 0.008);
    for (var i = 0; i < 14; i++) {
      final x = win.left + rng.nextDouble() * win.width;
      final y = win.top + rng.nextDouble() * win.height * 0.85;
      canvas.drawLine(Offset(x, y), Offset(x - s * 0.02, y + s * 0.06), rain);
    }
    final frame = Paint()
      ..color = const Color(0xFF6B4A2E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.03;
    canvas.drawRRect(RRect.fromRectAndRadius(win, Radius.circular(s * 0.04)), frame);
    canvas.drawLine(win.topCenter, win.bottomCenter, frame..strokeWidth = s * 0.02);
    // Mesa, libros y vela.
    canvas.drawRect(Rect.fromLTWH(0, s * 0.72, s, s * 0.28), Paint()..color = const Color(0xFF2A1D14));
    final colors = [DistrictPalette.crimson, DistrictPalette.forest, DistrictPalette.gold, const Color(0xFF3D4A6B)];
    var x = s * 0.12;
    for (var i = 0; i < 3; i++) {
      final h = s * (0.12 + rng.nextDouble() * 0.08);
      canvas.drawRect(Rect.fromLTWH(x, s * 0.72 - h, s * 0.08, h), Paint()..color = colors[(seed + i) % 4]);
      x += s * 0.09;
    }
    final candle = Offset(s * 0.72, s * 0.62);
    canvas.drawRect(Rect.fromLTWH(candle.dx - s * 0.03, candle.dy, s * 0.06, s * 0.1),
        Paint()..color = const Color(0xFFF2EDE2));
    canvas.drawCircle(candle.translate(0, -s * 0.03), s * 0.16,
        Paint()
          ..shader = RadialGradient(colors: [
            const Color(0xFFFFC46B).withValues(alpha: 0.55),
            const Color(0x00FFC46B),
          ]).createShader(Rect.fromCircle(center: candle, radius: s * 0.16)));
    canvas.drawOval(Rect.fromCenter(center: candle.translate(0, -s * 0.03), width: s * 0.04, height: s * 0.07),
        Paint()..color = const Color(0xFFFFE2A0));
  }

  @override
  bool shouldRepaint(_CoverPainter old) => old.category != category || old.seed != seed;
}

/// Ecualizador visual. NO analiza el audio (las plataformas no exponen el
/// espectro de forma uniforme): es una animación ambiental que solo se mueve
/// mientras suena la música, y así se indica en su descripción accesible.
class AmbientEqualizer extends StatefulWidget {
  const AmbientEqualizer({super.key, required this.playing, this.bars = 16, this.height = 22, this.color});

  final bool playing;
  final int bars;
  final double height;
  final Color? color;

  @override
  State<AmbientEqualizer> createState() => _AmbientEqualizerState();
}

class _AmbientEqualizerState extends State<AmbientEqualizer> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 6));

  void _sync() {
    final run = widget.playing && MotionScope.ambient(context);
    if (run && !_c.isAnimating) _c.repeat();
    if (!run && _c.isAnimating) _c.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(AmbientEqualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? DistrictColors.of(context).crimson;
    return Tooltip(
      message: 'Animación ambiental: no analiza el audio',
      child: Semantics(
        label: 'Animación ambiental del reproductor (no es un analizador de audio)',
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size(widget.bars * 6.0, widget.height),
            painter: _EqPainter(_c, widget.bars, color, widget.playing),
          ),
        ),
      ),
    );
  }
}

class _EqPainter extends CustomPainter {
  _EqPainter(this.anim, this.bars, this.color, this.playing) : super(repaint: anim);

  final Animation<double> anim;
  final int bars;
  final Color color;
  final bool playing;

  @override
  void paint(Canvas canvas, Size size) {
    final t = anim.value * 6;
    final w = size.width / bars;
    for (var i = 0; i < bars; i++) {
      final v = playing
          ? 0.25 +
              0.75 *
                  (0.5 +
                          0.5 *
                              math.sin(t * (2.1 + (i % 5) * 0.37) + i * 1.3) *
                              math.sin(t * (1.3 + (i % 3) * 0.21) + i))
                      .abs()
          : 0.12 + 0.1 * ((i * 7) % 5) / 5;
      final h = size.height * v.clamp(0.08, 1.0);
      final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(i * w + w * 0.2, size.height - h, w * 0.6, h), Radius.circular(w * 0.3));
      canvas.drawRRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [color, Color.lerp(color, DistrictPalette.gold, 0.6)!],
            ).createShader(rect.outerRect));
    }
  }

  @override
  bool shouldRepaint(_EqPainter old) => old.playing != playing || old.color != color || old.bars != bars;
}

/// Controles de reproducción (aleatorio, anterior, reproducir/pausar,
/// siguiente, repetición).
class TransportControls extends ConsumerWidget {
  const TransportControls({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playing = ref.watch(musicControllerProvider.select((s) => s.playing));
    final loading = ref.watch(musicControllerProvider.select((s) => s.loading));
    final shuffle = ref.watch(musicControllerProvider.select((s) => s.prefs.shuffle));
    final repeat = ref.watch(musicControllerProvider.select((s) => s.prefs.repeat));
    final ctl = ref.read(musicControllerProvider.notifier);
    final c = DistrictColors.of(context);
    final big = compact ? 40.0 : 54.0;
    return Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
      if (!compact)
        IconButton(
          tooltip: shuffle ? 'Aleatorio activado' : 'Aleatorio desactivado',
          isSelected: shuffle,
          color: shuffle ? c.fire : c.muted,
          icon: const Icon(Icons.shuffle_rounded),
          onPressed: () => ctl.setShuffle(!shuffle),
        ),
      IconButton(
        tooltip: 'Anterior',
        icon: const Icon(Icons.skip_previous_rounded),
        onPressed: ctl.previous,
      ),
      SizedBox.square(
        dimension: big,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: c.crimson, width: 2),
            boxShadow: [BoxShadow(color: c.crimson.withValues(alpha: playing ? 0.6 : 0.25), blurRadius: 16)],
          ),
          child: IconButton(
            tooltip: playing ? 'Pausar' : 'Reproducir',
            iconSize: big * 0.55,
            icon: loading
                ? SizedBox.square(
                    dimension: big * 0.4, child: const CircularProgressIndicator(strokeWidth: 2))
                : Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
            onPressed: ctl.toggle,
          ),
        ),
      ),
      IconButton(tooltip: 'Siguiente', icon: const Icon(Icons.skip_next_rounded), onPressed: ctl.next),
      if (!compact)
        IconButton(
          tooltip: repeat.label,
          color: repeat == MusicRepeatMode.off ? c.muted : c.fire,
          icon: Icon(repeat == MusicRepeatMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded),
          onPressed: ctl.cycleRepeat,
        ),
    ]);
  }
}

/// Barra de progreso interactiva con tiempos.
class TrackProgress extends ConsumerWidget {
  const TrackProgress({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pos = ref.watch(musicControllerProvider.select((s) => s.position));
    final dur = ref.watch(musicControllerProvider.select((s) => s.duration));
    final c = DistrictColors.of(context);
    final max = dur.inMilliseconds <= 0 ? 1.0 : dur.inMilliseconds.toDouble();
    final value = pos.inMilliseconds.clamp(0, max.toInt()).toDouble();
    return Row(children: [
      Text(fmtDuration(pos), style: TextStyle(fontSize: 11.5, color: c.muted)),
      Expanded(
        child: SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            activeTrackColor: c.fire,
            thumbColor: c.gold,
            inactiveTrackColor: Colors.white.withValues(alpha: 0.15),
          ),
          child: Slider(
            value: value,
            max: max,
            semanticFormatterCallback: (v) => 'Posición ${fmtDuration(Duration(milliseconds: v.round()))}',
            onChanged: dur.inMilliseconds <= 0
                ? null
                : (v) => ref.read(musicControllerProvider.notifier).seek(Duration(milliseconds: v.round())),
          ),
        ),
      ),
      Text(fmtDuration(dur), style: TextStyle(fontSize: 11.5, color: c.muted)),
    ]);
  }
}

/// Volumen de la música con silencio.
class VolumeControl extends ConsumerWidget {
  const VolumeControl({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vol = ref.watch(musicControllerProvider.select((s) => s.prefs.musicVolume));
    final muted = ref.watch(musicControllerProvider.select((s) => s.prefs.muted));
    final ctl = ref.read(musicControllerProvider.notifier);
    return Row(children: [
      IconButton(
        tooltip: muted ? 'Activar sonido' : 'Silenciar',
        icon: Icon(muted || vol == 0 ? Icons.volume_off_rounded : (vol < 0.5 ? Icons.volume_down_rounded : Icons.volume_up_rounded)),
        onPressed: ctl.toggleMute,
      ),
      Expanded(
        child: Slider(
          value: muted ? 0 : vol,
          label: '${(vol * 100).round()} %',
          semanticFormatterCallback: (v) => 'Volumen de la música ${(v * 100).round()} %',
          onChanged: ctl.setVolume,
        ),
      ),
    ]);
  }
}

/// Panel "Música de estudio" del dashboard.
class MusicPanel extends ConsumerWidget {
  const MusicPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(musicControllerProvider.select((s) => s.current));
    final playing = ref.watch(musicControllerProvider.select((s) => s.playing));
    final error = ref.watch(musicControllerProvider.select((s) => s.error));
    final source = ref.watch(musicControllerProvider.select((s) => s.prefs.lastSource));
    final favs = ref.watch(musicControllerProvider.select((s) => s.prefs.favorites));
    final ctl = ref.read(musicControllerProvider.notifier);
    final c = DistrictColors.of(context);
    return GlassPanel(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Icon(Icons.music_note_rounded, color: c.gold),
          const SizedBox(width: 8),
          Expanded(
            child: Text('Música de estudio',
                style: c.cinematic ? displayFont(size: 17, color: c.gold) : Theme.of(context).textTheme.titleMedium),
          ),
          AmbientEqualizer(playing: playing),
          IconButton(
            tooltip: 'Abrir la biblioteca',
            icon: const Icon(Icons.library_music_outlined),
            onPressed: () => context.go('/musica'),
          ),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: _SourceButton(
              label: MusicCategory.anthem.label,
              icon: Icons.flag_rounded,
              selected: source == 'anthem',
              onTap: () => ctl.playSource('anthem'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _SourceButton(
              label: 'Lo-fi',
              icon: Icons.headphones_rounded,
              selected: source == 'lofi',
              onTap: () => ctl.playSource('lofi'),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          TrackCover(track: current, size: 52),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(current?.title ?? 'Elige Himno o Lo-fi',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w800, color: c.text)),
              Text(
                current == null ? 'La música empieza cuando tú la pones' : '${current.artist} · ${current.category.label}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: c.muted),
              ),
            ]),
          ),
          if (current != null)
            IconButton(
              tooltip: favs.contains(current.id) ? 'Quitar de favoritas' : 'Añadir a favoritas',
              color: favs.contains(current.id) ? c.crimson : c.muted,
              icon: Icon(favs.contains(current.id) ? Icons.favorite_rounded : Icons.favorite_border_rounded),
              onPressed: () => ctl.toggleFavorite(current.id),
            ),
        ]),
        const TrackProgress(),
        const Center(child: TransportControls()),
        const VolumeControl(),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(children: [
              Expanded(child: Text(error, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.error))),
              if (source == 'anthem')
                TextButton(onPressed: () => importAudio(context, ref, category: 'anthem'), child: const Text('Importar')),
              IconButton(tooltip: 'Cerrar aviso', icon: const Icon(Icons.close, size: 18), onPressed: ctl.clearError),
            ]),
          ),
      ]),
    );
  }
}

class _SourceButton extends StatelessWidget {
  const _SourceButton({required this.label, required this.icon, required this.selected, required this.onTap});

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return HoverLift(
      onTap: onTap,
      borderRadius: 12,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: selected ? c.crimson.withValues(alpha: 0.35) : Colors.white.withValues(alpha: 0.04),
          border: Border.all(color: selected ? c.fire : Colors.white.withValues(alpha: 0.15), width: selected ? 1.6 : 1),
          boxShadow: [if (selected) BoxShadow(color: c.fire.withValues(alpha: 0.35), blurRadius: 12)],
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, size: 18, color: selected ? c.gold : c.muted),
          const SizedBox(width: 6),
          Flexible(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w700, color: c.text, fontSize: 13)),
          ),
        ]),
      ),
    );
  }
}

/// Reproductor compacto que acompaña en todas las pantallas.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key, this.vertical = false});

  final bool vertical;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(musicControllerProvider.select((s) => s.current));
    if (current == null) return const SizedBox.shrink();
    final playing = ref.watch(musicControllerProvider.select((s) => s.playing));
    final c = DistrictColors.of(context);
    final ctl = ref.read(musicControllerProvider.notifier);
    return GlassPanel(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      radius: 14,
      child: Row(children: [
        TrackCover(track: current, size: 34),
        const SizedBox(width: 8),
        Expanded(
          child: InkWell(
            onTap: () => context.go('/musica'),
            child: Text(current.title,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.text)),
          ),
        ),
        AmbientEqualizer(playing: playing, bars: 5, height: 14),
        IconButton(
          tooltip: playing ? 'Pausar música' : 'Reproducir música',
          visualDensity: VisualDensity.compact,
          icon: Icon(playing ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded, color: c.gold),
          onPressed: ctl.toggle,
        ),
        if (!vertical)
          IconButton(
            tooltip: 'Siguiente',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.skip_next_rounded),
            onPressed: ctl.next,
          ),
      ]),
    );
  }
}
