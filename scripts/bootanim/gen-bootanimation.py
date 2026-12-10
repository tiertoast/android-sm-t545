#!/usr/bin/env python3
"""Animazione di avvio nostra (originale, stile "Material": quattro punti nei colori Google).
Uso: python3 gen-bootanimation.py <out/bootanimation.zip>   (serve Pillow)
part0: i punti compaiono uno alla volta | part1: onda in loop finché Android non è pronto |
part2: i punti si riuniscono al centro e spariscono. Zip senza compressione, come richiede bootanimation.
"""
import io
import math
import sys
import zipfile

from PIL import Image, ImageDraw

W = H = 600          # tela (centrata sullo schermo 1200x1920)
FPS = 60
SS = 2               # supersampling per bordi morbidi
R = 22               # raggio punto
GAP = 72             # distanza tra i centri
AMP = 46             # altezza del salto
COLORS = [(0x42, 0x85, 0xF4), (0xEA, 0x43, 0x35), (0xFB, 0xBC, 0x05), (0x34, 0xA8, 0x53)]
X0 = [W / 2 + (i - 1.5) * GAP for i in range(4)]


def frame(dots):
    """dots: lista di (x, y, raggio, alfa 0..1)"""
    im = Image.new('RGB', (W * SS, H * SS), (0, 0, 0))
    d = ImageDraw.Draw(im)
    for (x, y, r, a), c in zip(dots, COLORS):
        if r <= 0 or a <= 0:
            continue
        col = tuple(int(v * a) for v in c)   # sfondo nero: alfa = moltiplicazione
        d.ellipse([(x - r) * SS, (y - r) * SS, (x + r) * SS, (y + r) * SS], fill=col)
    return im.resize((W, H), Image.LANCZOS)


def ease_back(t, s=1.9):
    t = max(0.0, min(1.0, t)) - 1
    return t * t * ((s + 1) * t + s) + 1


def ease_inout(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def part0():
    n = 42
    out = []
    for f in range(n):
        dots = []
        for i in range(4):
            t = (f - i * 6) / 18
            dots.append((X0[i], H / 2, R * max(0.0, ease_back(t)) if t > 0 else 0, 1.0))
        out.append(frame(dots))
    return out


def part1():
    n = FPS            # 1 s per ciclo, loop perfetto
    out = []
    for f in range(n):
        dots = []
        for i in range(4):
            ph = (f / n - i * 0.11) % 1.0
            up = math.sin(ph * 2 * math.pi)
            y = H / 2 - AMP * max(0.0, up)
            sq = 1 + 0.10 * min(0.0, up)              # leggero schiacciamento quando "tocca terra"
            dots.append((X0[i], y, R * sq, 1.0))
        out.append(frame(dots))
    return out


def part2():
    n = 36
    out = []
    for f in range(n):
        t = ease_inout(f / (n - 1))
        dots = []
        for i in range(4):
            x = X0[i] + (W / 2 - X0[i]) * t
            r = R * (1 - 0.35 * t)
            a = 1.0 if t < 0.6 else max(0.0, 1 - (t - 0.6) / 0.4)
            dots.append((x, H / 2, r, a))
        out.append(frame(dots))
    return out


def main(out):
    parts = [('part0', part0()), ('part1', part1()), ('part2', part2())]
    desc = '%d %d %d\nc 1 0 part0\nc 0 0 part1\nc 1 0 part2\n' % (W, H, FPS)
    with zipfile.ZipFile(out, 'w', zipfile.ZIP_STORED) as z:
        z.writestr('desc.txt', desc)
        for name, frames in parts:
            for k, im in enumerate(frames):
                b = io.BytesIO()
                im.save(b, 'PNG', optimize=True)
                z.writestr('%s/%05d.png' % (name, k), b.getvalue())
    print('ok', out, sum(len(f) for _, f in parts), 'frame')


if __name__ == '__main__':
    main(sys.argv[1])
