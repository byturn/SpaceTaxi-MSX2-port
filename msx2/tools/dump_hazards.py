"""Contact sheet of per-level sprite files SPRITES_x.prg (hires 24x21, slots 3-7 are hires yellow) -> out/hazard_sheet.png
Usage: python -I dump_hazards.py"""
import os
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__))
PRG = os.path.join(HERE, '..', '..', 'disasm', 'prg'); OUT = os.path.join(HERE, '..', 'out')
files = sorted(f for f in os.listdir(PRG) if f.startswith('SPRITES_'))
S = 4; maxn = 15
im = Image.new('RGB', (maxn * 26 * S + 40, len(files) * 24 * S), (30, 30, 30)); px = im.load(); dr = ImageDraw.Draw(im)
for r, f in enumerate(files):
    d = open(os.path.join(PRG, f), 'rb').read()[2:]
    dr.text((2, r * 24 * S + 4), f[8], fill=(255, 255, 255))
    for i in range(len(d) // 64):
        b = d[i * 64:i * 64 + 63]
        for y in range(21):
            for x in range(24):
                if b[y * 3 + x // 8] >> (7 - x % 8) & 1:
                    for a in range(S):
                        for c in range(S): px[40 + i * 26 * S + x * S + a, r * 24 * S + y * S + c] = (191, 206, 114)
im.save(os.path.join(OUT, 'hazard_sheet.png'))
print(len(files), 'files')
