"""8x8 C64 glyph -> 6x8 MSX glyph.
 * glyph touching the left column (tiles, graphics): per-row area resample 8 -> 6 (coverage >= 0.5)
 * text-like glyph (column 0 empty): ink columns are merged pairwise (cheapest: identical neighbours, nearest the centre) until the ink is <= 5 columns wide,
   then it is left aligned (width 5) or centred (narrower) in the 6-dot cell: stems stay solid, M keeps its V, no 3-dot stems.
Reference implementation for the Z80 version in plat2.asm.  Usage: python -I glyph6.py  (writes out/glyph6_test.png)"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), 't6502'))


def area_row(b, y=0):
    """graphics (terrain, borders): 8 -> 6 dots in three steps: (1) every dot repeated 4 times (8 -> 32), (2) every 4th of those removed uniformly (32 -> 24),
    (3) groups of 4 -> one dot by majority (24 -> 6).  The groups are then px0, px1+px2 (2:2), px3, px4, px5+px6 (2:2), px7: the 2:2 groups take the left or the right
    dot by the parity of the coordinates (output x + row y): even = left, odd = right."""
    px = [(b >> (7 - c)) & 1 for c in range(8)]
    v = [px[0], 0, px[3], px[4], 0, px[7]]
    for x, (l, r) in ((1, (px[1], px[2])), (4, (px[5], px[6]))):
        v[x] = l if l == r else (l if (x + y) % 2 == 0 else r)
    d = 0
    for k in range(6): d = (d << 1) | v[k]
    return d << 2


def conv(rows):
    if rows[0] == 0xFF and rows[7] == 0xFF and all(b & 0x81 == 0x81 for b in rows):
        # inverse video box (the digits of the status panel): the digit is the hole; convert the hole like a text glyph and invert back
        inner = conv_text([0] + [(~b) & 0xFF for b in rows[1:7]] + [0])
        return [0xFC] + [(~r) & 0xFC for r in inner[1:7]] + [0xFC]
    return conv_text(rows)


def conv_text(rows):
    cols = [sum(((rows[r] >> (7 - c)) & 1) << r for r in range(8)) for c in range(8)]
    if cols[0]:
        return [area_row(b, r) for r, b in enumerate(rows)]
    nz = [c for c in range(8) if cols[c]]
    if not nz: return [0] * 8
    ink = cols[nz[0]:nz[-1] + 1]
    if cols[7] and (len(ink) <= 4 or all(b == 0 or b & (b + 1) == 0 for b in rows)):   # narrow ink, or slopes (every row a run ending at the right edge)
        return [area_row(b, r) for r, b in enumerate(rows)]       # narrow ink at the right edge (border lines, corners): graphics, keep their position
    while True:
        n = len(ink)
        if n > 5:
            best = min(range(n - 1), key=lambda i: (bin(ink[i] ^ ink[i + 1]).count('1') * 16 + abs(2 * i + 1 - (n - 1)), i))
        elif n == 4 and ink[1] == ink[2] and bin(ink[1]).count('1') >= 6:
            best = 1                                    # a 2-dot stem in a 4-wide glyph (I, 1): make it 1 dot
        else:
            break
        ink[best] |= ink[best + 1]
        del ink[best + 1]
    w = len(ink)
    o = 0 if w == 5 else (6 - w) // 2
    d = [0] * 6
    for k in range(w): d[o + k] = ink[k]
    return [sum(((d[c] >> r) & 1) << (7 - c) for c in range(6)) for r in range(8)]


if __name__ == '__main__':
    from c64img import load_prg
    from PIL import Image
    a, ch = load_prg('TAXI_CHAR')
    text = ['SELECT SHIFT: MORNING SHIFT - BEGINNER', 'SHORT -N- SWEET  HEY, TAXI!  SKY SCRAPER', 'ABCDEFGHIJKLMNOPQRSTUVWXYZ 0123456789 .,!:-']
    S = 4
    im = Image.new('RGB', (40 * 8 * S, len(text) * 2 * 10 * S), (0, 0, 0))
    px = im.load()
    for ti, t in enumerate(text):
        for method in (0, 1):
            for k, chh in enumerate(t):
                g = ch[ord(chh) * 8:ord(chh) * 8 + 8]
                rows = [area_row(b) for b in g] if method == 0 else conv(list(g))
                for r in range(8):
                    for c in range(6):
                        if rows[r] >> (7 - c) & 1:
                            for y in range(S):
                                for x in range(S): px[(k * 7 + c) * S + x, ((ti * 2 + method) * 10 + r) * S + y] = (120, 220, 220)
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'out', 'glyph6_test.png')
    im.crop((0, 0, 40 * 7 * S, len(text) * 2 * 10 * S)).save(out)
    print(out)
