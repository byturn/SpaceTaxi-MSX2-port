"""Redraw the snowflake frames P0..P2 of level P: six arms (the horizontal axis and the diagonals at 60 degrees), side branches at 60 degrees to the arms,
dotted like the C64 sprites; drawn for the right half and mirrored -> art/hazards.txt blocks"""
import math
CX, CY = 8, 9
def rnd(v): return int(math.floor(v + 0.5))
def flake(Lh, Ld, branches):
    pts = {(0, 0)}                                                  # the centre dot
    def vec(a): return math.cos(math.radians(a)), math.sin(math.radians(a))
    for th in (0, 60, -60):
        c, s = vec(th)
        L = Lh if th == 0 else Ld
        for t in range(2, L + 1):                                    # a gap between the centre dot and the arms
            if th != 0 and t % 2 == 1 and t != L: continue   # the diagonals are dotted
            pts.add((rnd(t * c), rnd(t * s)))
        for (tb, bl) in branches:
            tb = tb if th != 0 else min(tb, Lh - 2)
            for sg in (-1, 1):
                bc, bs = vec(th + sg * 60)
                for k in range(1, bl + 1):
                    pts.add((rnd(tb * c + k * bc), rnd(tb * s + k * bs)))
    g = [[0] * 16 for _ in range(19)]
    for (x, y) in pts:
        for mx in (-1, 1):
            gx, gy = CX + mx * x, CY - y
            if 0 <= gx < 16 and 0 <= gy < 19: g[gy][gx] = 1
    return g
FR = {0: flake(6, 7, [(4, 1)]), 1: flake(7, 8, [(4, 1), (6, 2)]), 2: flake(7, 9, [(3, 1), (5, 2), (7, 2)])}
def txt(g): return '\n'.join(''.join('#' if v else '.' for v in r) for r in g)
if __name__ == '__main__':
    for k in FR: print(k); print(txt(FR[k])); print()
