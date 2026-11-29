"""Redraw the snowflake frames P0..P2 of level P (six arms: the horizontal axis and four diagonals, like the C64 sprites) -> art/hazards.txt blocks"""
import sys
CX, CY = 8, 9
def line(x0, y0, x1, y1):
    pts = []; dx = abs(x1 - x0); dy = abs(y1 - y0); sx = 1 if x0 < x1 else -1; sy = 1 if y0 < y1 else -1; err = dx - dy
    while True:
        pts.append((x0, y0))
        if x0 == x1 and y0 == y1: break
        e2 = 2 * err
        if e2 > -dy: err -= dy; x0 += sx
        if e2 < dx: err += dx; y0 += sy
    return pts
def flake(h, dx, dy, branch):
    g = [[0] * 16 for _ in range(19)]
    def put(x, y):
        if 0 <= x < 16 and 0 <= y < 19: g[y][x] = 1
    # horizontal arms (with a one dot gap at the hub)
    for sx in (-1, 1):
        for x, y in line(CX + sx * 1, CY, CX + sx * h, CY): put(x, y)
        bx = CX + sx * (h - 2)
        for k in range(1, branch + 1): put(bx - sx * 0 + sx * k * 0, CY - k); put(bx, CY + k)   # ticks across the arm
    # four diagonal arms
    for sx in (-1, 1):
        for sy in (-1, 1):
            pts = line(CX + sx * 2, CY + sy * 2, CX + sx * dx, CY + sy * dy)
            for x, y in pts: put(x, y)
            if branch:
                bx, by = pts[len(pts) * 2 // 3]
                put(bx + sx, by); put(bx - sx, by)
    return g
FR = {0: flake(6, 4, 5, 1), 1: flake(7, 3, 7, 1), 2: flake(7, 2, 8, 1)}
def txt(g): return '\n'.join(''.join('#' if v else '.' for v in r) for r in g)
if __name__ == '__main__':
    for k in FR: print(k); print(txt(FR[k])); print()
