"""Contact sheet of TAXI_SPRI blocks as C64 multicolor (slot-1 colors) with block pointers.
Usage: python -I dump_walkers.py [first last]"""
import os, sys
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__))
SPRI = os.path.join(HERE, '..', '..', 'disasm', 'prg', 'TAXI_SPRI.prg')
OUT = os.path.join(HERE, '..', 'out')
RGB = {1: (136, 57, 50), 2: (80, 68, 155), 3: (191, 206, 114)}   # 01 red MC0, 10 blue, 11 yellow MC1
def block(ptr):
    d = open(SPRI, 'rb').read()[2:]
    o = (ptr - 0xC0) * 64
    return d[o:o + 63]
def mcrows(ptr):
    b = block(ptr); rows = []
    for y in range(21):
        r = ''
        for x in range(3):
            v = b[y * 3 + x]
            for s in (6, 4, 2, 0):
                r += '.RBY'[(v >> s) & 3]
        rows.append(r)       # 12 mc pixels per row (each 2 dots wide)
    return rows
if __name__ == '__main__':
    a = int(sys.argv[1], 16) if len(sys.argv) > 1 else 0xC2
    z = int(sys.argv[2], 16) if len(sys.argv) > 2 else 0xDB
    n = z - a + 1; S = 6
    im = Image.new('RGB', (n * 30 * S, 24 * S + 14), (30, 30, 30)); px = im.load(); dr = ImageDraw.Draw(im)
    for i, p in enumerate(range(a, z + 1)):
        dr.text((i * 30 * S + 4, 0), '%02X' % p, fill=(255, 255, 255))
        for y, r in enumerate(mcrows(p)):
            for x, c in enumerate(r):
                if c != '.':
                    col = {'R': RGB[1], 'B': RGB[2], 'Y': RGB[3]}[c]
                    for dx in range(2 * S):
                        for dy in range(S):
                            px[i * 30 * S + 4 + x * 2 * S + dx, 14 + y * S + dy] = col
    im.save(os.path.join(OUT, 'walker_sheet.png'))
