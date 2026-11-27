"""Passenger (slot 1) frames $C2-$CB -> 16x16 Y/B/R art (x0.8, same scale as taxi) -> 2 OR-ed MSX2 sprite planes.
art/walkers.txt is generated once (if missing) and is then the hand-editable source of truth.
Output: out/walker_sprites.bin (10 frames x 2 planes x 48 bytes = 960), out/walker_preview.png
Usage: python -I build_walkers.py [--regen]"""
import os, sys
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dump_walkers import mcrows
HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.join(HERE, '..', 'art', 'walkers.txt'); OUT = os.path.join(HERE, '..', 'out')
PTRS = list(range(0xC2, 0xCC)); MOFF = 1.0   # mc pixel offset of dest x=0

def gen(ptr):
    """vertical 1:1 (C64 200 lines ~ MSX 212), horizontal x0.8 by POINT sampling of the mc pixels (crisp 1-dot features)."""
    mc = mcrows(ptr)                       # 12 mc pixels (2 C64 dots each) x 21 rows
    rows = []
    for sy in range(21):
        r = ''
        for dx in range(16):
            mx = int((dx + 0.5) / 1.6 + MOFF)
            c = mc[sy][mx] if 0 <= mx < 12 else '.'
            r += c
        rows.append(r)
    while rows and not rows[-1].strip('.'): rows.pop()
    while rows and not rows[0].strip('.'): rows.pop(0)
    return rows

def load():
    fr, cur = {}, None
    for ln in open(ART, encoding='utf-8'):
        ln = ln.rstrip('\n')
        if ln.startswith('#') or not ln.strip(): continue
        if ln.startswith('['): cur = ln.strip('[]'); fr[cur] = []
        else: assert len(ln) == 16, (cur, ln); fr[cur].append(ln)
    for k in fr: fr[k] += ['.' * 16] * (16 - len(fr[k]))
    return fr

def pat(rows):
    b = bytearray()
    for hx in (0, 8):
        for y in range(16):
            v = 0
            for x in range(8): v = (v << 1) | (rows[y][hx + x] == '#')
            b.append(v)
    return bytes(b)

def main():
    if '--regen' in sys.argv or not os.path.exists(ART):
        with open(ART, 'w', encoding='utf-8') as f:
            f.write('# Passenger walk/wave frames $C2-$CB, 16 dots wide (x0.8), Y/B/R like the taxi (2 OR-ed planes). Auto draft, hand-refine freely.\n')
            f.write('# $C2/$C3 walk left, $C4/$C5 walk right, $C6-$CB wave/alight/fade. Rows below the art are transparent.\n')
            for p in PTRS:
                f.write('[%02X]\n' % p); f.write('\n'.join(gen(p)) + '\n')
    fr = load(); data = bytearray(); S = 8
    im = Image.new('RGB', (len(PTRS) * 20 * S, 20 * S), (40, 40, 40)); px = im.load()
    rgb = {'Y': (191, 206, 114), 'B': (80, 68, 155), 'R': (136, 57, 50)}
    for n, p in enumerate(PTRS):
        rows = fr['%02X' % p]
        A = [''.join('#' if c in 'YR' else '.' for c in r) for r in rows]
        B = [''.join('#' if c in 'BR' else '.' for c in r) for r in rows]
        data += pat(A) + bytes([1 if '#' in r else 0 for r in A])
        data += pat(B) + bytes([(2 | 0x40) if '#' in r else 0 for r in B])
        for y in range(16):
            for x in range(16):
                if rows[y][x] in rgb:
                    for a in range(S):
                        for b in range(S): px[(n * 20 + 2 + x) * S + a, (2 + y) * S + b] = rgb[rows[y][x]]
    open(os.path.join(OUT, 'walker_sprites.bin'), 'wb').write(data)
    im.save(os.path.join(OUT, 'walker_preview.png'))
    print('wrote', len(data), 'bytes;', 'max used rows', max(sum(1 for r in v if r.strip('.')) for v in fr.values()))
main()
