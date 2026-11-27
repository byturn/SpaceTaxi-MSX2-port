"""Extract the Space Taxi level data and the 6x8 charset for the MSX2 port.
Per level (TAXI_MOD_x loaded at $7530, 3000 bytes):
  $7530 screen codes (1000)   $7918 color RAM dump (1000, low nibble = color, high nibble ignored)
  $7D00 params: pad table etc. (up to $7D66), $7D66 hook JMP slots, $7D78 level name, $7D98.. hook code + text (translated separately)
Outputs (data/):
  level_<X>.scr  level_<X>.col (nibbles, 1 byte per cell) level_<X>.par ($7D00-$7D66) level_<X>.tail ($7D66-$80E8, hook module)
  charset6.bin   256 chars x 8 rows, 1 byte per row, bits 7-2 = 6 dots (resampled 8 -> 6, coverage >= 0.5)
  levels_report.txt
Usage: python -I extract_levels.py"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), 't6502'))
from c64img import *

ROOT = os.path.join(HERE, '..', '..')
DATA = os.path.join(ROOT, 'data')


def charset6():
    a, d = load_prg('TAXI_CHAR')
    assert a == 0x2800 and len(d) >= 2048
    out = bytearray()
    for c in range(256):
        for r in range(8):
            b = d[c * 8 + r]
            v = 0
            for j in range(6):
                x0, x1 = j * 8 / 6.0, (j + 1) * 8 / 6.0
                cov = 0.0
                for sx in range(int(x0), min(8, int(x1) + 1)):
                    w = min(x1, sx + 1) - max(x0, sx)
                    if w > 0 and b >> (7 - sx) & 1:
                        cov += w
                v = (v << 1) | (1 if cov / (x1 - x0) >= 0.5 else 0)
            out.append(v << 2)
    return bytes(out)


def rle_size(b):
    """rough size of a (value, run<=255) RLE, 2 bytes per run"""
    n, i = 0, 0
    while i < len(b):
        j = i
        while j < len(b) and b[j] == b[i] and j - i < 255:
            j += 1
        n += 2
        i = j
    return n


def main():
    os.makedirs(DATA, exist_ok=True)
    rep = []
    tot_scr = tot_col = 0
    for lv in LEVELS:
        a, d = load_prg('TAXI_MOD_' + lv)
        assert a == MOD_START and len(d) == 3000, (lv, a, len(d))
        scr = d[0:1000]
        col = bytes(x & 15 for x in d[0x3E8:0x7D0])
        par = d[0x7D00 - MOD_START:0x7D66 - MOD_START]
        tail = d[0x7D66 - MOD_START:]
        for ext, blob in (('scr', scr), ('col', col), ('par', par), ('tail', tail)):
            open(os.path.join(DATA, 'level_%s.%s' % (lv, ext)), 'wb').write(blob)
        npads = par[9]
        used = sorted(set(scr))
        cols = sorted(set(col))
        s_rle, c_rle = rle_size(scr), rle_size(col)
        tot_scr += s_rle
        tot_col += c_rle
        name = ''.join(chr(c) if 32 <= c < 127 else '?' for c in tail[0x7D78 - 0x7D66:0x7D78 - 0x7D66 + 28]).strip()
        rep.append('%s  "%s"  pads=%d  distinct chars=%d  colors=%d  rle scr=%d col=%d  tail=%d' % (lv, name, npads, len(used), len(cols), s_rle, c_rle, len(tail)))
    cs = charset6()
    open(os.path.join(DATA, 'charset6.bin'), 'wb').write(cs)
    rep.append('RLE totals over 25 levels: screens %d bytes, colors %d bytes (raw %d)' % (tot_scr, tot_col, 25 * 2000))
    open(os.path.join(DATA, 'levels_report.txt'), 'w', encoding='utf-8').write('\n'.join(rep) + '\n')
    print('\n'.join(rep))


main()
