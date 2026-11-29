#!/usr/bin/env python3
"""Compositor de la música original de Repasa.

Genera, solo con síntesis (sin muestras ni grabaciones de terceros):
  * 5 pistas Lo-fi instrumentales para estudiar (MP3, ~2 min cada una).
  * Efectos cortos del modo supervivencia (WAV).

Todo es original y se publica con la app bajo CC0 (dominio público): puedes
usarlo, cambiarlo y compartirlo sin atribución. Las progresiones de acordes
son genéricas del jazz/lo-fi (no se pueden registrar); las melodías se
generan con una semilla fija, así que el resultado es reproducible.

Uso:  python3 tools/audio/compose_lofi.py app/assets/audio
Requiere numpy, scipy y ffmpeg (con libmp3lame).
"""

from __future__ import annotations

import os
import subprocess
import sys
import tempfile
import wave

import numpy as np
from scipy import signal

SR = 44100

NOTE = {'C': 0, 'C#': 1, 'Db': 1, 'D': 2, 'D#': 3, 'Eb': 3, 'E': 4, 'F': 5,
        'F#': 6, 'Gb': 6, 'G': 7, 'G#': 8, 'Ab': 8, 'A': 9, 'A#': 10, 'Bb': 10, 'B': 11}
QUALITY = {
    'maj7': [0, 4, 7, 11], 'maj9': [0, 4, 7, 11, 14], 'm7': [0, 3, 7, 10],
    'm9': [0, 3, 7, 10, 14], '7': [0, 4, 7, 10], '9': [0, 4, 7, 10, 14],
    '13': [0, 4, 10, 14, 21], 'm7b5': [0, 3, 6, 10], '7b9': [0, 4, 7, 10, 13],
    'add9': [0, 4, 7, 14], 'm11': [0, 3, 7, 10, 14, 17], '6/9': [0, 4, 9, 14],
}


def midi_hz(m: float) -> float:
    return 440.0 * 2 ** ((m - 69) / 12)


def parse_chord(name: str) -> tuple[int, list[int]]:
    root = name[:2] if len(name) > 1 and name[1] in '#b' else name[:1]
    return NOTE[root], QUALITY[name[len(root):]]


def adsr(n: int, a: float, d: float, s: float, r: float) -> np.ndarray:
    """Envolvente simple en muestras (a, d, r en segundos; s nivel)."""
    env = np.full(n, s, dtype=np.float64)
    na, nd, nr = int(a * SR), int(d * SR), int(r * SR)
    na = max(1, min(na, n))
    env[:na] = np.linspace(0, 1, na)
    if na < n:
        nd2 = min(nd, n - na)
        env[na:na + nd2] = np.linspace(1, s, nd2) if nd2 > 0 else env[na:na + nd2]
    nr = min(nr, n)
    if nr > 0:
        env[n - nr:] *= np.linspace(1, 0, nr)
    return env


def epiano(freq: float, dur: float, vel: float, rng: np.random.Generator) -> np.ndarray:
    """Piano eléctrico por FM (púa + cuerpo), con trémolo suave."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    detune = 1 + rng.normal(0, 0.0007)
    f = freq * detune
    idx = 1.6 * vel * np.exp(-t * 3.2) + 0.25
    mod = np.sin(2 * np.pi * f * t) * idx
    body = np.sin(2 * np.pi * f * t + mod)
    tine = np.sin(2 * np.pi * f * 14.0 * t) * np.exp(-t * 28) * 0.12 * vel
    env = np.exp(-t * (1.1 + freq / 900)) * adsr(n, 0.004, 0.05, 1.0, 0.25)
    trem = 1 + 0.08 * np.sin(2 * np.pi * 4.6 * t)
    return (body + tine) * env * trem * vel


def soft_lead(freq: float, dur: float, vel: float) -> np.ndarray:
    """Voz melódica suave (triángulo filtrado con vibrato lento)."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.2 * t) * np.clip(t * 2, 0, 1)
    phase = np.cumsum(freq * vib) / SR
    tri = 2 * np.abs(2 * (phase % 1) - 1) - 1
    env = adsr(n, 0.03, 0.2, 0.7, 0.18)
    return tri * env * vel


def bass(freq: float, dur: float, vel: float) -> np.ndarray:
    n = int(dur * SR)
    t = np.arange(n) / SR
    x = np.sin(2 * np.pi * freq * t) + 0.25 * np.sin(4 * np.pi * freq * t)
    x = np.tanh(1.6 * x)
    return x * adsr(n, 0.01, 0.15, 0.75, 0.08) * vel


def kick(vel: float) -> np.ndarray:
    n = int(0.42 * SR)
    t = np.arange(n) / SR
    f = 46 + 70 * np.exp(-t * 32)
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 7.5)
    return np.tanh(x * 1.8) * vel


def snare(vel: float, rng: np.random.Generator) -> np.ndarray:
    n = int(0.28 * SR)
    t = np.arange(n) / SR
    noise = rng.normal(0, 1, n)
    b, a = signal.butter(2, [900 / (SR / 2), 5200 / (SR / 2)], btype='band')
    noise = signal.lfilter(b, a, noise) * np.exp(-t * 18)
    tone = np.sin(2 * np.pi * 190 * t) * np.exp(-t * 30) * 0.6
    return (noise * 0.9 + tone) * vel


def hat(vel: float, rng: np.random.Generator, open_: bool = False) -> np.ndarray:
    n = int((0.18 if open_ else 0.05) * SR)
    t = np.arange(n) / SR
    noise = rng.normal(0, 1, n)
    b, a = signal.butter(2, 7000 / (SR / 2), btype='high')
    return signal.lfilter(b, a, noise) * np.exp(-t * (14 if open_ else 70)) * vel * 0.35


def place(buf: np.ndarray, x: np.ndarray, start: float, pan: float = 0.0) -> None:
    """Mezcla x (mono) en buf (estéreo) en el segundo `start` con panorama."""
    i = int(start * SR)
    if i >= buf.shape[0]:
        return
    j = min(buf.shape[0], i + len(x))
    seg = x[: j - i]
    left = np.cos((pan + 1) * np.pi / 4)
    right = np.sin((pan + 1) * np.pi / 4)
    buf[i:j, 0] += seg * left
    buf[i:j, 1] += seg * right


def vinyl(n: int, rng: np.random.Generator, amount: float) -> np.ndarray:
    hiss = rng.normal(0, 1, n)
    b, a = signal.butter(1, [1500 / (SR / 2), 9000 / (SR / 2)], btype='band')
    hiss = signal.lfilter(b, a, hiss) * 0.008
    clicks = np.zeros(n)
    for pos in rng.integers(0, n, size=int(n / SR * 6)):
        ln = int(rng.integers(8, 40))
        clicks[pos:pos + ln] += rng.normal(0, 0.25, len(clicks[pos:pos + ln])) * np.linspace(1, 0, len(clicks[pos:pos + ln]))
    return (hiss + clicks * 0.35) * amount


def lowpass(x: np.ndarray, cutoff: float, order: int = 2) -> np.ndarray:
    b, a = signal.butter(order, cutoff / (SR / 2), btype='low')
    return signal.lfilter(b, a, x, axis=0)


def compose(spec: dict, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    bpm = spec['bpm']
    beat = 60 / bpm
    bar = beat * 4
    prog = spec['progression']
    sections = spec['sections']  # lista de (compases, capas)
    total_bars = sum(b for b, _ in sections)
    n = int((total_bars * bar + 3.0) * SR)
    mix = np.zeros((n, 2))
    drums = np.zeros((n, 2))
    swing = spec.get('swing', 0.12)
    base = spec['octave']

    def swung(pos_eighths: int) -> float:
        # Corchea en tiempo débil retrasada (swing).
        return pos_eighths * beat / 2 + (swing * beat / 2 if pos_eighths % 2 else 0)

    scale = [0, 2, 3, 5, 7, 8, 10] if spec.get('minor') else [0, 2, 4, 7, 9]
    key = NOTE[spec['key']]
    bar_i = 0
    motif = None
    for bars, layers in sections:
        for _ in range(bars):
            t0 = bar_i * bar
            chord = prog[bar_i % len(prog)]
            root, ints = parse_chord(chord)
            # Voicing cercano alrededor de la octava base.
            voicing = [base + root + i for i in ints[1:]]
            voicing = [v - 12 if v > base + 16 else v for v in voicing]
            if 'keys' in layers:
                pattern = spec.get('comp', [(0, 3.4), (2.5, 1.4)])
                for off, dur in pattern:
                    vel = 0.20 + rng.normal(0, 0.02)
                    for k, m in enumerate(sorted(voicing)):
                        place(mix, epiano(midi_hz(m), dur * beat, vel, rng),
                              t0 + off * beat + k * 0.012 + abs(rng.normal(0, 0.004)),
                              pan=-0.25 + 0.5 * k / max(1, len(voicing) - 1))
            if 'bass' in layers:
                bm = base - 24 + root
                for off, dur, interval in spec.get('bassline', [(0, 1.5, 0), (2.5, 0.5, 7), (3, 0.8, 0)]):
                    place(mix, bass(midi_hz(bm + interval), dur * beat, 0.32), t0 + off * beat)
            if 'drums' in layers:
                for e in range(8):
                    st = t0 + swung(e)
                    if e in spec.get('kicks', (0, 5)):
                        place(drums, kick(0.68), st)
                    if e in (2, 6):
                        place(drums, snare(0.32 + rng.normal(0, 0.03), rng), st + 0.01, pan=0.05)
                    if rng.random() > 0.12:
                        place(drums, hat(0.55 + rng.normal(0, 0.08), rng, open_=(e == 7 and rng.random() < 0.3)), st, pan=0.3)
            if 'melody' in layers:
                if motif is None or bar_i % 4 == 0:
                    # Motivo de 4–6 notas de la escala, con silencios.
                    length = int(rng.integers(4, 7))
                    motif = []
                    pos = float(rng.choice([0, 0.5, 1]))
                    degree = int(rng.integers(0, len(scale)))
                    for _ in range(length):
                        degree = int(np.clip(degree + rng.choice([-2, -1, 1, 1, 2]), 0, len(scale) * 2 - 1))
                        dur = float(rng.choice([0.5, 1, 1, 1.5]))
                        motif.append((pos, dur, degree))
                        pos += dur + float(rng.choice([0, 0, 0.5]))
                        if pos >= 3.5:
                            break
                for pos, dur, degree in motif:
                    m = base + 12 + key + scale[degree % len(scale)] + 12 * (degree // len(scale))
                    place(mix, soft_lead(midi_hz(m), dur * beat * 0.95, 0.10), t0 + pos * beat, pan=0.15)
            bar_i += 1

    # "Bombeo" suave de la mezcla con el bombo y ruido de vinilo.
    env = np.ones(n)
    for b in range(total_bars):
        for e in spec.get('kicks', (0, 5)):
            i = int((b * bar + swung(e)) * SR)
            ln = int(0.25 * SR)
            if i + ln < n:
                env[i:i + ln] *= 1 - 0.22 * np.exp(-np.linspace(0, 5, ln))
    mix = mix * env[:, None]
    drums = lowpass(drums, 6500)
    out = mix + drums * 0.9
    out = lowpass(out, spec.get('cutoff', 5200), order=1)
    v = vinyl(n, rng, spec.get('vinyl', 1.0))
    out[:, 0] += v
    out[:, 1] += np.roll(v, 37)
    # Desvanecimientos de entrada y salida.
    fade_in, fade_out = int(1.5 * SR), int(4.0 * SR)
    out[:fade_in] *= np.linspace(0, 1, fade_in)[:, None]
    out[-fade_out:] *= np.linspace(1, 0, fade_out)[:, None]
    # Nivel: RMS objetivo ~ -18 dBFS y pico máximo -1 dBFS (limitador suave).
    rms = np.sqrt(np.mean(out ** 2))
    out *= (10 ** (-18 / 20)) / max(rms, 1e-9)
    out = np.tanh(out * 1.1) / np.tanh(1.1)
    peak = np.max(np.abs(out))
    out *= min(1.0, 10 ** (-1 / 20) / max(peak, 1e-9))
    return out


TRACKS = [
    {
        'id': 'lofi-01', 'title': 'Brasas en la ventana', 'key': 'C', 'bpm': 74, 'octave': 60,
        'progression': ['Fmaj9', 'Em7', 'Dm9', 'Cmaj7'],
        'sections': [(4, {'keys'}), (8, {'keys', 'bass', 'drums'}), (8, {'keys', 'bass', 'drums', 'melody'}),
                     (8, {'keys', 'bass', 'drums'}), (8, {'keys', 'bass', 'drums', 'melody'}), (4, {'keys'})],
    },
    {
        'id': 'lofi-02', 'title': 'Lluvia sobre el distrito', 'key': 'A', 'minor': True, 'bpm': 70, 'octave': 58,
        'progression': ['Am9', 'D9', 'Gmaj7', 'Cmaj7', 'Fmaj7', 'Bm7b5', 'E7b9', 'Am9'],
        'comp': [(0, 1.8), (1.75, 0.6), (2.5, 1.3)], 'swing': 0.16, 'vinyl': 1.4, 'cutoff': 4600,
        'sections': [(4, {'keys'}), (8, {'keys', 'bass', 'drums'}), (8, {'keys', 'bass', 'drums', 'melody'}),
                     (8, {'keys', 'bass', 'drums', 'melody'}), (4, {'keys', 'bass'})],
    },
    {
        'id': 'lofi-03', 'title': 'Vigilia antes del alba', 'key': 'D', 'minor': True, 'bpm': 80, 'octave': 59,
        'progression': ['Dm9', 'G13', 'Cmaj9', 'A7b9'],
        'kicks': (0, 3, 5), 'bassline': [(0, 1.0, 0), (1.5, 0.5, 0), (2.5, 1.0, 7), (3.5, 0.4, 10)],
        'sections': [(4, {'keys', 'bass'}), (8, {'keys', 'bass', 'drums'}), (8, {'keys', 'bass', 'drums', 'melody'}),
                     (8, {'keys', 'bass', 'drums'}), (8, {'keys', 'bass', 'drums', 'melody'}), (4, {'keys'})],
    },
    {
        'id': 'lofi-04', 'title': 'Bosque al amanecer', 'key': 'Eb', 'bpm': 66, 'octave': 58,
        'progression': ['Ebmaj7', 'Cm9', 'Fm9', 'Bb13'],
        'comp': [(0, 3.8)], 'swing': 0.08, 'cutoff': 4200, 'vinyl': 0.8,
        'sections': [(4, {'keys'}), (8, {'keys', 'bass'}), (8, {'keys', 'bass', 'drums', 'melody'}),
                     (8, {'keys', 'bass', 'drums', 'melody'}), (4, {'keys'})],
    },
    {
        'id': 'lofi-05', 'title': 'Guardia nocturna', 'key': 'E', 'minor': True, 'bpm': 78, 'octave': 59,
        'progression': ['Em9', 'Cmaj7', 'Am9', 'B7'],
        'kicks': (0, 4, 5), 'swing': 0.14,
        'sections': [(4, {'keys'}), (8, {'keys', 'bass', 'drums'}), (8, {'keys', 'bass', 'drums', 'melody'}),
                     (8, {'keys', 'bass', 'drums'}), (8, {'keys', 'bass', 'drums', 'melody'}), (4, {'keys', 'bass'})],
    },
]


def write_wav(path: str, x: np.ndarray, sr: int = SR) -> None:
    x = np.clip(x, -1, 1)
    pcm = (x * 32767).astype('<i2')
    ch = 1 if pcm.ndim == 1 else pcm.shape[1]
    with wave.open(path, 'wb') as w:
        w.setnchannels(ch)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(pcm.tobytes())


def encode_mp3(wav: str, mp3: str, title: str) -> None:
    subprocess.run(
        ['ffmpeg', '-v', 'error', '-y', '-i', wav, '-codec:a', 'libmp3lame', '-b:a', '128k',
         '-metadata', f'title={title}', '-metadata', 'artist=Repasa (original)',
         '-metadata', 'copyright=CC0 1.0', mp3],
        check=True,
    )


# ------------------------------------------------------------------- efectos

def sfx(name: str, rng: np.random.Generator) -> np.ndarray:
    sr = SR
    if name == 'heal':
        out = np.zeros(int(0.7 * sr))
        for k, m in enumerate([76, 79, 84]):
            x = epiano(midi_hz(m), 0.55, 0.5, rng)
            i = int(k * 0.07 * sr)
            out[i:i + len(x)] += x[: len(out) - i]
        return out * 0.8
    if name == 'damage':
        n = int(0.45 * sr)
        t = np.arange(n) / sr
        thud = np.sin(2 * np.pi * np.cumsum(70 + 90 * np.exp(-t * 25)) / sr) * np.exp(-t * 9)
        b, a = signal.butter(2, 2500 / (sr / 2), btype='low')
        crunch = signal.lfilter(b, a, rng.normal(0, 1, n)) * np.exp(-t * 16) * 0.6
        return np.tanh((thud + crunch) * 1.5) * 0.8
    if name == 'shield':
        n = int(0.8 * sr)
        t = np.arange(n) / sr
        x = sum(np.sin(2 * np.pi * f * t) * np.exp(-t * (3 + i)) for i, f in enumerate([880, 1320, 1760, 2640]))
        return x / 4 * (1 + 0.3 * np.sin(2 * np.pi * 9 * t)) * 0.7
    if name == 'victory':
        out = np.zeros(int(2.2 * sr))
        seq = [(0.0, 67, 0.25), (0.18, 72, 0.25), (0.36, 76, 0.25), (0.54, 79, 1.4)]
        for st, m, d in seq:
            for detune in (0, 12):
                x = soft_lead(midi_hz(m + detune), d, 0.35 if detune == 0 else 0.12)
                i = int(st * sr)
                out[i:i + len(x)] += x[: len(out) - i]
        for m in (60, 64, 67, 72):
            x = epiano(midi_hz(m), 1.6, 0.35, rng)
            i = int(0.54 * sr)
            out[i:i + len(x)] += x[: len(out) - i]
        return out * 0.8
    if name == 'defeat':
        out = np.zeros(int(2.4 * sr))
        for st, m in [(0.0, 64), (0.35, 63), (0.7, 60)]:
            x = soft_lead(midi_hz(m), 0.9 if m != 60 else 1.6, 0.3)
            i = int(st * sr)
            out[i:i + len(x)] += x[: len(out) - i]
        drone = bass(midi_hz(36), 2.3, 0.35)
        out[: len(drone)] += drone
        return lowpass(out, 2500) * 0.8
    if name == 'reveal':
        n = int(0.25 * sr)
        t = np.arange(n) / sr
        b, a = signal.butter(2, [1200 / (sr / 2), 6000 / (sr / 2)], btype='band')
        x = signal.lfilter(b, a, rng.normal(0, 1, n)) * np.sin(np.pi * t / t[-1]) ** 2
        return x * 0.35
    if name == 'unlock':
        out = np.zeros(int(1.3 * sr))
        for k, m in enumerate([84, 88, 91, 96]):
            x = epiano(midi_hz(m), 0.9, 0.4, rng)
            i = int(k * 0.06 * sr)
            out[i:i + len(x)] += x[: len(out) - i]
        return out * 0.7
    raise ValueError(name)


def main() -> None:
    dest = sys.argv[1] if len(sys.argv) > 1 else 'app/assets/audio'
    os.makedirs(os.path.join(dest, 'lofi'), exist_ok=True)
    os.makedirs(os.path.join(dest, 'sfx'), exist_ok=True)
    only = set(sys.argv[2:])
    with tempfile.TemporaryDirectory() as tmp:
        for i, spec in enumerate(TRACKS):
            if only and spec['id'] not in only:
                continue
            audio = compose(spec, seed=1000 + i)
            wav = os.path.join(tmp, spec['id'] + '.wav')
            write_wav(wav, audio)
            mp3 = os.path.join(dest, 'lofi', spec['id'] + '.mp3')
            encode_mp3(wav, mp3, spec['title'])
            print(f"{spec['id']}: {spec['title']} · {len(audio) / SR:.0f} s · {os.path.getsize(mp3) // 1024} KB")
    rng = np.random.default_rng(7)
    for name in ['heal', 'damage', 'shield', 'victory', 'defeat', 'reveal', 'unlock']:
        x = sfx(name, rng)
        x = x / max(1e-9, np.max(np.abs(x))) * 0.85
        b, a = signal.butter(1, 20 / (SR / 2), btype='high')
        x = signal.lfilter(b, a, x)
        fade = min(len(x), int(0.02 * SR))
        x[-fade:] *= np.linspace(1, 0, fade)
        # Mono a 22,05 kHz: archivos pequeños.
        y = signal.resample_poly(x, 1, 2)
        write_wav(os.path.join(dest, 'sfx', name + '.wav'), y, SR // 2)
        print(f'sfx/{name}.wav')


if __name__ == '__main__':
    main()
