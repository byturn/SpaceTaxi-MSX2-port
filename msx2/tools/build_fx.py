"""Hazard (per-level SPRITES_x, hires yellow) and explosion (TAXI_SPRI $CC-$D8, multicolor) sprites for MSX2 mode-2 hw sprites.
Rules (same as taxi/passenger): vertical 1:1 with the C64 art, horizontal ~x0.75 (capped to 16 dots wide per frame set),
colors free per dot. Tall frames (>16 rows) use a SECOND plane stacked under the first (16 x up to 32).
 - hazards: mono, palette idx1 (yellow): 2 planes/frame (top 16 rows, bottom 16 rows) x (32 pattern + 16 color) = 96 bytes
 - explosion: Y/B/R as OR pairs, 2 pairs stacked = 4 planes/frame = 192 bytes
art/hazards.txt and art/explosion.txt are generated once (if missing or --regen) and are then the hand-editable sources.
Outputs: out/hazard_sprites.bin, out/explosion_sprites.bin, out/hazard_preview.png, out/explosion_preview.png
Usage: python -I build_fx.py [--regen]"""
import os, sys
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dump_walkers import mcrows
HERE = os.path.dirname(os.path.abspath(__file__))
PRG = os.path.join(HERE, '..', '..', 'disasm', 'prg')
ART = os.path.join(HERE, '..', 'art')
OUT = os.path.join(HERE, '..', 'out')
RGB = {'#': (191, 206, 114), 'Y': (191, 206, 114), 'B': (80, 68, 155), 'R': (136, 57, 50)}


def hires_frames(letter):
    d = open(os.path.join(PRG, 'SPRITES_%s.prg' % letter), 'rb').read()[2:]
    fr = []
    for i in range(len(d) // 64):
        b = d[i * 64:i * 64 + 63]
        g = [''.join('#' if b[y * 3 + x // 8] >> (7 - x % 8) & 1 else '.' for x in range(24)) for y in range(21)]
        n = sum(r.count('#') for r in g)
        fr.append(None if n == 0 or n > 230 else g)  # empty or striped data block -> skip
    return fr


def resample(grids, kx, cx, ox, W=16):
    """dest x covers source [cx+(x-ox)/kx, cx+(x+1-ox)/kx); area coverage, dominant non-empty char if >= 0.5"""
    out = []
    for g in grids:
        rows = []
        for r in g:
            s = ''
            for dx in range(W):
                x0 = cx + (dx - ox) / kx
                x1 = cx + (dx + 1 - ox) / kx
                cnt = {}
                tot = 0.0
                for sx in range(max(0, int(x0)), min(24, int(x1) + 1)):
                    w = min(x1, sx + 1) - max(x0, sx)
                    if w <= 0:
                        continue
                    tot += w
                    cnt[r[sx]] = cnt.get(r[sx], 0) + w
                f = sum(v for k, v in cnt.items() if k != '.')
                s += max((k for k in cnt if k != '.'), key=lambda k: cnt[k]) if tot and f / tot >= 0.5 else '.'
            rows.append(s)
        out.append(rows)
    return out


def gen_set(frames):
    xs = [x for g in frames for r in g for x, c in enumerate(r) if c != '.']
    ys = [y for g in frames for y, r in enumerate(g) if r.strip('.')]
    x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
    w = x1 - x0 + 1
    kx = min(0.75, 16.0 / w)
    ox = (16 - w * kx) / 2  # center the union box horizontally
    res = resample([g[y0:y1 + 1] for g in frames], kx, x0, ox)
    return res, kx, y1 - y0 + 1


def write_art(path, head, sections):
    with open(path, 'w', encoding='utf-8') as f:
        f.write(head)
        for name, rows, note in sections:
            f.write('[%s]%s\n' % (name, note))
            f.write('\n'.join(rows) + '\n')


def read_art(path):
    fr, order, cur = {}, [], None
    for ln in open(path, encoding='utf-8'):
        ln = ln.rstrip('\n')
        if ln.startswith('# ') or not ln.strip():  # art rows may start with '#', comments are '# '
            continue
        if ln.startswith('['):
            cur = ln[1:ln.index(']')]
            fr[cur] = []
            order.append(cur)
        else:
            assert len(ln) == 16, (cur, ln)
            fr[cur].append(ln)
    for k in fr:
        assert len(fr[k]) <= 32, k
        fr[k] += ['.' * 16] * (32 - len(fr[k]))
    return fr, order


def pat(rows16, ch):
    b = bytearray()
    for hx in (0, 8):
        for y in range(16):
            v = 0
            for x in range(8):
                v = (v << 1) | (rows16[y][hx + x] in ch)
            b.append(v)
    return bytes(b)


def build_regen():
    secs = []
    for L in 'CEFGKMPRWY':
        fr = hires_frames(L)
        good = [(i, g) for i, g in enumerate(fr) if g]
        if not good:
            continue
        res, kx, h = gen_set([g for _, g in good])
        for (i, _), rows in zip(good, res):
            secs.append(('%s%d' % (L, i), rows, '  # set %s kx=%.2f h=%d' % (L, kx, h)))
    write_art(os.path.join(ART, 'hazards.txt'),
              '# Per-level hazard sprites (C64 slots 3-7, hires yellow) -> MSX2 16 wide x up to 32 tall (2nd plane stacked under rows 16+).\n'
              '# Vertical 1:1, horizontal x0.75 (shrunk per set only if wider than 16). Auto draft, hand-refine freely. # = yellow (palette idx1).\n',
              secs)
    ex = []
    for p in range(0xCC, 0xD9):
        ex.append((p, [''.join(c * 2 for c in r) for r in mcrows(p)]))
    xs = [x for _, g in ex for r in g for x, c in enumerate(r) if c != '.']
    ys = [y for _, g in ex for y, r in enumerate(g) if r.strip('.')]
    x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
    w = x1 - x0 + 1
    kx = min(0.75, 16.0 / w)
    ox = (16 - w * kx) / 2
    res = resample([g[y0:y1 + 1] for _, g in ex], kx, x0, ox)
    write_art(os.path.join(ART, 'explosion.txt'),
              '# Taxi explosion / debris ($CC-$D8 of TAXI_SPRI, multicolor) -> 16 wide x up to 32 tall, Y/B/R (2 OR-ed planes per 16 rows, 4 planes total).\n'
              '# Vertical 1:1, horizontal x%.2f. Auto draft, hand-refine freely.\n' % kx,
              [('%02X' % p, rows, '') for (p, _), rows in zip(ex, res)])


def main():
    if '--regen' in sys.argv or not os.path.exists(os.path.join(ART, 'hazards.txt')):
        build_regen()
    S = 4
    fr, order = read_art(os.path.join(ART, 'hazards.txt'))
    data = bytearray()
    COLS = 12
    im = Image.new('RGB', (COLS * 18 * S, ((len(order) + COLS - 1) // COLS) * 34 * S), (40, 40, 40))
    px = im.load()
    for n, k in enumerate(order):
        rows = fr[k]
        for half in (0, 1):
            r16 = rows[half * 16:half * 16 + 16]
            data += pat(r16, '#') + bytes([1 if '#' in r else 0 for r in r16])
        for y in range(32):
            for x in range(16):
                if rows[y][x] == '#':
                    for a in range(S):
                        for b in range(S):
                            px[((n % COLS) * 18 + 1 + x) * S + a, ((n // COLS) * 34 + 1 + y) * S + b] = RGB['#']
    open(os.path.join(OUT, 'hazard_sprites.bin'), 'wb').write(data)
    im.save(os.path.join(OUT, 'hazard_preview.png'))
    print('hazards', len(order), 'frames', len(data), 'bytes')
    fr, order = read_art(os.path.join(ART, 'explosion.txt'))
    data = bytearray()
    COLS = 12
    im = Image.new('RGB', (COLS * 18 * S, ((len(order) + COLS - 1) // COLS) * 34 * S), (40, 40, 40))
    px = im.load()
    for n, k in enumerate(order):
        rows = fr[k]
        for half in (0, 1):
            r16 = rows[half * 16:half * 16 + 16]
            A = [''.join('#' if c in 'YR' else '.' for c in r) for r in r16]
            B = [''.join('#' if c in 'BR' else '.' for c in r) for r in r16]
            data += pat(A, '#') + bytes([1 if '#' in r else 0 for r in A])
            data += pat(B, '#') + bytes([(2 | 0x40) if '#' in r else 0 for r in B])
        for y in range(32):
            for x in range(16):
                if rows[y][x] in RGB:
                    for a in range(S):
                        for b in range(S):
                            px[((n % COLS) * 18 + 1 + x) * S + a, ((n // COLS) * 34 + 1 + y) * S + b] = RGB[rows[y][x]]
    open(os.path.join(OUT, 'explosion_sprites.bin'), 'wb').write(data)
    im.save(os.path.join(OUT, 'explosion_preview.png'))
    print('explosion', len(order), 'frames', len(data), 'bytes')


main()
