"""8x8 C64 glyph -> 6x8 MSX glyph.
 * glyph touching the left column (tiles, graphics): per-row area resample 8 -> 6 (coverage >= 0.5)
 * text-like glyph (column 0 empty): ink columns are merged pairwise (cheapest: identical neighbours, nearest the centre) until the ink is <= 5 columns wide,
   then it is left aligned (width 5) or centred (narrower) in the 6-dot cell: stems stay solid, M keeps its V, no 3-dot stems.
Reference implementation for the Z80 version in plat2.asm.  Usage: python -I glyph6.py  (writes out/glyph6_test.png)"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), 't6502'))


def area_row(b):
    v = 0
    for j in range(6):
        x0, x1 = j * 8 / 6.0, (j + 1) * 8 / 6.0
        cov = 0.0
        for sx in range(int(x0), min(8, int(x1) + 1)):
            w = min(x1, sx + 1) - max(x0, sx)
            if w > 0 and b >> (7 - sx) & 1: cov += w
        v = (v << 1) | (1 if cov / (x1 - x0) >= 0.5 else 0)
    return v << 2


def conv(rows):
    cols = [sum(((rows[r] >> (7 - c)) & 1) << r for r in range(8)) for c in range(8)]
    if cols[0]:
        return [area_row(b) for b in rows]
    nz = [c for c in range(8) if cols[c]]
    if not nz: return [0] * 8
    ink = cols[nz[0]:nz[-1] + 1]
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
