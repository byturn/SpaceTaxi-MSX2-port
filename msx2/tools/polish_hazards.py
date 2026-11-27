"""One-off hand-polish pass for art/hazards.txt: replaces selected auto-draft frames by clean dot-level art.
Each new frame is centered horizontally in the 16-dot cell and vertically on the old frame's bbox center
(keeps the sprite anchor). Idempotent. Usage: python -I polish_hazards.py"""
import os, math
HERE = os.path.dirname(os.path.abspath(__file__))
PATH = os.path.join(HERE, '..', 'art', 'hazards.txt')


def ellipse_rows(widths, gaps=()):
    rows = []
    for w in widths:
        r = ''.join('#' for _ in range(w))
        r = ''.join('.' if i in [g - (max(widths) - w) // 2 for g in gaps] else c for i, c in enumerate(r)) if gaps else r
        rows.append(r.center(max(widths), '.'))
    return rows


def blob(radius, dots):
    """filled circle + splatter dots (dx,dy) relative to center; returns 16-wide rows"""
    size = 16
    grid = [['.'] * size for _ in range(size + 4)]
    cx, cy = 7.5, 9.5
    for y in range(len(grid)):
        for x in range(size):
            if (x - cx) ** 2 + (y - cy) ** 2 <= radius ** 2:
                grid[y][x] = '#'
    for dx, dy in dots:
        x, y = int(cx + dx + 0.5), int(cy + dy + 0.5)
        if 0 <= y < len(grid) and 0 <= x < size:
            grid[y][x] = '#'
    return [''.join(r) for r in grid if '#' in r]


def burst(radius, dash):
    size = 21
    cx = cy = size // 2
    g = [['.'] * size for _ in range(size)]
    g[cy][cx] = '#'
    for k in range(1, radius + 1):
        if dash(k):
            for dx, dy in ((k, 0), (-k, 0), (0, k), (0, -k), (k, k), (-k, k), (k, -k), (-k, -k)):
                g[cy + dy][cx + dx] = '#'
    rows = [''.join(r) for r in g]
    rows = [r for r in rows if '#' in r]
    cols = [i for i in range(size) if any(r[i] == '#' for r in rows)]
    return [r[min(cols):max(cols) + 1] for r in rows]


STAR = [
    "#",
    "#",
    "###",
    "###########",
    ".#########.",
    "..#######..",
    "..#######..",
    ".####.####.",
    ".###...###.",
]
STAR = [r.center(11, '.') if len(r) < 11 else r for r in STAR]

NEW = {
    'E0': ["..##..", ".####.", "######", "######", "######", ".####.", "..##.."],
    'M0': ["..##..", ".####.", "######", "######", ".####.", "..##.."],
    'R0': ["..####..", ".##..##.", "###..###", "###..###", "###..###", "###..###", ".##..##.", "..####.."],
    'R1': ["..####..", ".######.", "##.##.##", "########", "########", "##.##.##", ".######.", "..####.."],
    'R2': ["..####..", ".######.", "########", "########", "########", "########", ".######.", "..####.."],
    'C5': ellipse_rows([4, 6, 8, 10, 10, 10, 8, 6, 4]),
    'C6': ellipse_rows([4, 6, 8, 8, 8, 6, 4]),
    'C7': ellipse_rows([2, 4, 4, 4, 2]),
    'C8': ["..####..", ".##..##.", "###..###", "###..###", "###..###", ".##..##.", "..####.."],
    'C9': ellipse_rows([4, 6, 8, 10, 10, 10, 8, 6, 4], gaps=(3, 6)),
    'G0': blob(5.2, [(-7, -3), (7, -4), (-6, 5), (6, 6), (0, -7.5), (-2, 8), (3, 8)]),
    'G1': blob(5.6, [(-7, 0), (7.5, -2), (-5, -6), (5, 6.5), (1, -8), (-3, 8)]),
    'G2': blob(6.2, [(-8, -2), (8, 3), (-6, 7), (5, -8), (0, 9)]),
    'P0': burst(4, lambda k: k % 2 == 1 or k == 4),
    'P1': burst(7, lambda k: k not in (3, 5)),
    'F2': STAR,
}


def load():
    fr, order, head, cur = {}, [], [], None
    for ln in open(PATH, encoding='utf-8').read().split('\n'):
        if cur is None and (ln.startswith('# ') or not ln.strip()):
            head.append(ln)
            continue
        if ln.startswith('['):
            cur = ln
            order.append(ln)
            fr[ln] = []
        elif ln.strip() or cur:
            fr[cur].append(ln)
    return head, order, fr


def bbox(rows):
    ys = [i for i, r in enumerate(rows) if '#' in r]
    return (ys[0], ys[-1]) if ys else (0, 0)


def main():
    head, order, fr = load()
    for key in order:
        name = key[1:key.index(']')]
        if name not in NEW:
            continue
        old = [r for r in fr[key] if r.strip()]
        y0, y1 = bbox(old)
        art = [a.center(16, '.') if len(a) < 16 else a for a in NEW[name]]
        assert all(len(a) == 16 for a in art), (name, [len(a) for a in art])
        ny0, ny1 = 0, len(art) - 1
        top = (y0 + y1) // 2 - (ny0 + ny1) // 2
        top = max(0, top)
        rows = ['.' * 16] * top + art
        last = max(len(old), len(rows))
        rows += ['.' * 16] * (last - len(rows))
        fr[key] = rows
    out = head[:]
    for key in order:
        out.append(key)
        out += [r for r in fr[key] if r != '']
    open(PATH, 'w', encoding='utf-8').write('\n'.join(out) + '\n')
    print('polished', len([k for k in order if k[1:k.index(']')] in NEW]), 'frames')


main()
