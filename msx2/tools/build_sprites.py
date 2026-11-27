"""Build MSX2 mode-2 hardware sprite data for the taxi from ASCII art.

Output:
  out/taxi_sprites.bin : 4 frames x 2 planes x (32 pattern + 16 color bytes) = 384 bytes
                         frame order: right-up, right-down, left-up, left-down
  out/taxi_preview.png : enlarged preview
Usage: python -I build_sprites.py
"""
import os, sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.join(HERE, '..', 'art', 'taxi_right.txt')
OUT = os.path.join(HERE, '..', 'out')

def parse(path):
    frames, cur = {}, None
    for ln in open(path, encoding='utf-8'):
        ln = ln.rstrip('\n')
        if ln.startswith('#') or not ln.strip():
            continue
        if ln.startswith('['):
            cur = ln.strip('[]'); frames[cur] = []
        else:
            assert len(ln) == 16, (cur, ln)
            frames[cur].append(ln)
    for k in frames:
        frames[k] += ['.' * 16] * (16 - len(frames[k]))
        assert len(frames[k]) == 16, k
    return frames

def mirror(rows):
    # mirror inside the used width so the art stays left-aligned for the OR with x offset
    w = max((max(r.rfind(c) for c in 'YBR') for r in rows if r.strip('.')), default=0) + 1
    return [r[:w][::-1] + '.' * (16 - w) for r in rows]

def planes(rows):
    """rows of Y/B/R/. -> (A rows, B rows): A=Y|R, B=B|R (overlap R = idx1|idx2 = 3)"""
    A = ['#' if c in 'YR' else '.' for c in ''.join(rows)]
    B = ['#' if c in 'BR' else '.' for c in ''.join(rows)]
    A = [''.join(A[i * 16:(i + 1) * 16]) for i in range(16)]
    B = [''.join(B[i * 16:(i + 1) * 16]) for i in range(16)]
    return A, B

def pattern(rows):
    b = bytearray()
    for half_x in (0, 8):  # TL, BL, TR, BR quadrants = left column bytes then right column bytes
        for y in range(16):
            v = 0
            for x in range(8):
                v = (v << 1) | (rows[y][half_x + x] == '#')
            b.append(v)
    return bytes(b)

COL_A, COL_B = 1, 2  # palette idx: 1=yellow, 2=blue, 3=red (OR)

def main():
    fr = parse(ART)
    order = [('right-up', fr['up']), ('right-down', fr['down']),
             ('left-up', mirror(fr['up'])), ('left-down', mirror(fr['down']))]
    data = bytearray()
    for name, rows in order:
        A, B = planes(rows)
        data += pattern(A) + bytes([COL_A if '#' in r else 0 for r in A])
        data += pattern(B) + bytes([(COL_B | 0x40) if '#' in r else 0 for r in B])  # 0x40 = CC (OR)
    os.makedirs(OUT, exist_ok=True)
    open(os.path.join(OUT, 'taxi_sprites.bin'), 'wb').write(data)
    S = 10
    rgb = {'Y': (191, 206, 114), 'B': (80, 68, 155), 'R': (136, 57, 50)}
    im = Image.new('RGB', (4 * 20 * S, 20 * S), (40, 40, 40)); px = im.load()
    for n, (name, rows) in enumerate(order):
        for y in range(16):
            for x in range(16):
                if rows[y][x] in rgb:
                    for a in range(S):
                        for b in range(S):
                            px[(n * 20 + 2 + x) * S + a, (2 + y) * S + b] = rgb[rows[y][x]]
    im.save(os.path.join(OUT, 'taxi_preview.png'))
    print('wrote', len(data), 'bytes (4 frames x 96)')

main()
