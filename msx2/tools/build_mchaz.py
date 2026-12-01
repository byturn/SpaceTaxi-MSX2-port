"""Multicolor hazard sprites of the levels that switch the hazard slots to multicolor ($D01C = $FF: levels C and K) -> art/hazards_mc.txt (written once, then hand-editable).
C64 multicolor: bits 01 = $D025 (red, R), 10 = the sprite colour of the slot ($D027 + slot, blue in practice, B), 11 = $D026 (yellow, Y).
Same geometry rules as build_fx.py (vertical 1:1, horizontal x0.75, capped to 16 dots per set, the union box centred); a frame is up to 32 rows tall.
On the MSX2 the three colours are two OR-ed planes (A = Y + R, palette entry 1; B = B + R, the slot colour with the CC bit; overlap = entry 3 = red).
Usage: python -I build_mchaz.py   (does nothing when art/hazards_mc.txt exists; delete it to regenerate)"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
PRG = os.path.join(HERE, '..', '..', 'disasm', 'prg')
ART = os.path.join(HERE, '..', 'art')
MC_SETS = 'CK'


def mc_frames(letter):
    d = open(os.path.join(PRG, 'SPRITES_%s.prg' % letter), 'rb').read()[2:]
    fr = []
    for i in range(len(d) // 64):
        b = d[i * 64:i * 64 + 63]
        n = sum(bin(x).count('1') for x in b)
        if n == 0 or n > 230:
            fr.append(None)             # empty or striped data block (level data): skipped like in hazards.txt
            continue
        g = []
        for y in range(21):
            s = ''
            for x in range(12):
                v = b[y * 3 + x // 4] >> (6 - 2 * (x % 4)) & 3
                s += ('.RBY'[v]) * 2
            g.append(s)
        fr.append(g)
    return fr


def resample(grids, kx, cx, ox, W=16):
    out = []
    for g in grids:
        rows = []
        for r in g:
            s = ''
            for dx in range(W):
                x0 = cx + (dx - ox) / kx
                x1 = cx + (dx + 1 - ox) / kx
                cnt, tot = {}, 0.0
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


def main():
    path = os.path.join(ART, 'hazards_mc.txt')
    if os.path.exists(path):
        return
    with open(path, 'w', encoding='utf-8') as f:
        f.write('# Multicolor hazard sprites (levels C and K: $D01C = $FF) -> 16 wide x up to 32 tall.  Y = yellow ($D026, palette entry 1), B = the sprite colour of the slot (blue, entry 2),\n'
                '# R = red ($D025, entry 3 = Y + B overlap).  Rows 0-15 and 16-31 are two plane groups (A = Y + R, B = B + R); at most 3 planes per frame (the lower half must be\n'
                '# Y only or B only).  Auto draft (tools/build_mchaz.py), hand-refine freely.  Comment lines start with "# "; art rows never do.\n')
        for L in MC_SETS:
            fr = mc_frames(L)
            good = [(i, g) for i, g in enumerate(fr) if g]
            xs = [x for _, g in good for r in g for x, c in enumerate(r) if c != '.']
            ys = [y for _, g in good for y, r in enumerate(g) if r.strip('.')]
            x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
            w = x1 - x0 + 1
            kx = min(0.75, 16.0 / w)
            ox = (16 - w * kx) / 2
            res = resample([g[y0:y1 + 1] for _, g in good], kx, x0, ox)
            for (i, _), rows in zip(good, res):
                f.write('[%s%d]  # set %s kx=%.2f h=%d top=%d\n' % (L, i, L, kx, y1 - y0 + 1, y0))
                f.write('\n'.join(rows) + '\n')


main()
