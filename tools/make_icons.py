#!/usr/bin/env python3
"""Genera los iconos de la versión web/PWA de Repasa (pantalla de inicio de
iPhone/iPad, Android y navegador) con el emblema original de la Academia del
Distrito: libro abierto con llama y corona de laurel.

Uso: python3 tools/make_icons.py tools/web_overrides/icons
Requiere Pillow.
"""
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

CARBON = (13, 15, 20)
SLATE = (26, 29, 39)
GOLD = (230, 181, 90)
GOLD_LIGHT = (247, 222, 159)
CRIMSON = (165, 42, 54)
FIRE = (241, 106, 56)
FLAME_LIGHT = (255, 213, 138)


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def emblem(size, maskable=False):
    s = size * 4  # supermuestreo para bordes suaves
    img = Image.new('RGB', (s, s), CARBON)
    d = ImageDraw.Draw(img)
    # Fondo radial.
    c = s / 2
    for r in range(int(s * 0.75), 0, -4):
        t = r / (s * 0.75)
        d.ellipse([c - r, c - r, c + r, c + r], fill=lerp((60, 30, 36), CARBON, t ** 0.7))
    k = 0.8 if maskable else 1.0  # zona segura de los iconos "maskable"
    R = s * 0.46 * k
    # Halo dorado.
    glow = Image.new('L', (s, s), 0)
    ImageDraw.Draw(glow).ellipse([c - R, c - R, c + R, c + R], fill=90)
    glow = glow.filter(ImageFilter.GaussianBlur(s * 0.04))
    img.paste(Image.new('RGB', (s, s), GOLD), (0, 0), glow)
    d = ImageDraw.Draw(img)
    # Disco interior oscuro (el halo queda solo por fuera).
    for r in range(int(R), 0, -3):
        t = r / R
        d.ellipse([c - r, c - r, c + r, c + r], fill=lerp((44, 22, 30), CARBON, t ** 1.6))
    # Anillos.
    w = int(s * 0.022 * k)
    d.ellipse([c - R, c - R, c + R, c + R], outline=GOLD, width=w)
    r2 = R * 0.88
    d.ellipse([c - r2, c - r2, c + r2, c + r2], outline=GOLD, width=max(2, w // 2))
    # Laurel.
    for side in (-1, 1):
        for i in range(7):
            a = math.pi / 2 + side * (0.35 + i * 0.27)
            px, py = c + math.cos(a) * R * 0.72, c + math.sin(a) * R * 0.72
            rot = a + side * 1.25
            lw, lh = R * 0.2, R * 0.085
            pts = []
            for j in range(24):
                t = j / 24 * 2 * math.pi
                x, y = math.cos(t) * lw / 2, math.sin(t) * lh / 2
                pts.append((px + x * math.cos(rot) - y * math.sin(rot), py + x * math.sin(rot) + y * math.cos(rot)))
            d.polygon(pts, fill=GOLD)

    def P(x, y):  # coordenadas relativas al emblema (0..1)
        return (c + (x - 0.5) * 2 * R * 1.08, c + (y - 0.5) * 2 * R * 1.08)

    by = 0.64
    def quad(p0, p1, p2, n=16):
        return [((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0],
                 (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1])
                for t in (i / n for i in range(n + 1))]

    book = (quad(P(0.5, by + 0.03), P(0.38, by - 0.05), P(0.27, by - 0.01))
            + [P(0.27, by + 0.09)]
            + quad(P(0.27, by + 0.09), P(0.38, by + 0.05), P(0.5, by + 0.12))
            + quad(P(0.5, by + 0.12), P(0.62, by + 0.05), P(0.73, by + 0.09))
            + [P(0.73, by - 0.01)]
            + quad(P(0.73, by - 0.01), P(0.62, by - 0.05), P(0.5, by + 0.03)))
    d.polygon(book, fill=GOLD)
    d.line([P(0.5, by + 0.03), P(0.5, by + 0.12)], fill=CARBON, width=max(2, w // 2))
    # Llama (degradado por capas).
    def flame(scale, color):
        pts = []
        for j in range(40):
            t = j / 39
            # Contorno de gota: ancho máximo abajo, punta arriba.
            y = by - 0.005 - t * 0.33 * scale
            width = 0.085 * scale * math.sin(math.pi * (1 - t) ** 0.8) * (1 - t * 0.35)
            pts.append(P(0.5 + width + 0.01 * math.sin(t * 6), y))
        for j in range(39, -1, -1):
            t = j / 39
            y = by - 0.005 - t * 0.33 * scale
            width = 0.085 * scale * math.sin(math.pi * (1 - t) ** 0.8) * (1 - t * 0.35)
            pts.append(P(0.5 - width + 0.006 * math.sin(t * 5), y))
        d.polygon(pts, fill=color)

    flame(1.0, CRIMSON)
    flame(0.8, FIRE)
    flame(0.5, FLAME_LIGHT)
    # Estrellas.
    for i, dy in ((-1, 0), (0, -0.02), (1, 0)):
        cx, cy = P(0.5 + i * 0.1, 0.17 + dy)
        rr = R * 0.06
        pts = []
        for j in range(10):
            ang = -math.pi / 2 + j * math.pi / 5
            rad = rr if j % 2 == 0 else rr * 0.45
            pts.append((cx + math.cos(ang) * rad, cy + math.sin(ang) * rad))
        d.polygon(pts, fill=GOLD_LIGHT)
    return img.resize((size, size), Image.LANCZOS)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else 'tools/web_overrides/icons'
    os.makedirs(out, exist_ok=True)
    for name, size, mask in [('Icon-192.png', 192, False), ('Icon-512.png', 512, False),
                             ('Icon-maskable-192.png', 192, True), ('Icon-maskable-512.png', 512, True)]:
        emblem(size, mask).save(os.path.join(out, name), optimize=True)
    emblem(64).save(os.path.join(os.path.dirname(out.rstrip('/')), 'favicon.png'), optimize=True)
    print('Iconos generados en', out)


if __name__ == '__main__':
    main()
