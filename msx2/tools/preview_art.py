"""Large preview of frames in art/hazards.txt or art/explosion.txt whose name starts with given prefixes.
Usage: python -I preview_art.py hazards C E G   -> out/prev_hazards_CEG.png"""
import os, sys
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.join(HERE, '..', 'art')
OUT = os.path.join(HERE, '..', 'out')
RGB = {'#': (191, 206, 114), 'Y': (191, 206, 114), 'B': (80, 68, 155), 'R': (136, 57, 50)}


def read(path):
    fr, order, cur = {}, [], None
    for ln in open(path, encoding='utf-8'):
        ln = ln.rstrip('\n')
        if ln.startswith('# ') or not ln.strip():
            continue
        if ln.startswith('['):
            cur = ln[1:ln.index(']')]
            fr[cur] = []
            order.append(cur)
        else:
            fr[cur].append(ln)
    return fr, order


def main():
    kind = sys.argv[1]
    pre = sys.argv[2:]
    fr, order = read(os.path.join(ART, kind + '.txt'))
    ks = [k for k in order if any(k.startswith(p) for p in pre)]
    S = 8
    COLS = 10
    rows_n = (len(ks) + COLS - 1) // COLS
    H = max(len(fr[k]) for k in ks)
    im = Image.new('RGB', (COLS * 18 * S, rows_n * (H + 3) * S), (40, 40, 40))
    px = im.load()
    dr = ImageDraw.Draw(im)
    for n, k in enumerate(ks):
        ox, oy = (n % COLS) * 18 * S, (n // COLS) * (H + 3) * S
        dr.text((ox + 4, oy), k, fill=(255, 255, 255))
        for y, r in enumerate(fr[k]):
            for x, c in enumerate(r):
                if c in RGB:
                    for a in range(S):
                        for b in range(S):
                            px[ox + (1 + x) * S + a, oy + (2 + y) * S + b] = RGB[c]
    p = os.path.join(OUT, 'prev_%s_%s.png' % (kind, ''.join(pre)))
    im.save(p)
    print(p, len(ks), 'frames, max rows', H)


main()
