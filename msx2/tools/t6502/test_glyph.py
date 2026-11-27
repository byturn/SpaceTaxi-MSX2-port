"""Check the Z80 conv_glyph (plat2.asm, run in z80sim) against tools/glyph6.py on the game charset and on random glyphs."""
import os, sys, random, re
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(HERE, '..'))
from z80sim import Z80
from glyph6 import conv
from c64img import load_prg
BUILD = os.path.join(HERE, '..', '..', 'build')
syms = {}
for ln in open(os.path.join(BUILD, 'plat2.sym')):
    m = re.match(r'([A-Za-z_][A-Za-z0-9_]*):\s*EQU\s+0x([0-9A-Fa-f]+)', ln, re.I)
    if m: syms[m.group(1)] = int(m.group(2), 16)
mem = bytearray(65536)
code = open(os.path.join(BUILD, 'plat2.bin'), 'rb').read()
mem[0x8000:0x8000 + len(code)] = code
z = Z80(mem)
z.rec = False
SRC, DST, RET = 0x2000, 0x2100, 0xFFF0
def run(rows):
    mem[SRC:SRC + 8] = bytes(rows)
    z.h, z.l = SRC >> 8, SRC & 0xFF
    z.d, z.e = DST >> 8, DST & 0xFF
    z.sp = 0xFE00
    z.push(RET)
    z.pc = syms['conv_glyph']
    n = 0
    while z.pc != RET:
        z.step(); n += 1
        assert n < 200000, 'runaway'
    return list(mem[DST:DST + 8])
a, ch = load_prg('TAXI_CHAR')
bad = 0
tests = [list(ch[i * 8:i * 8 + 8]) for i in range(256)]
random.seed(1)
tests += [[random.choice([0, 0, 0x3C, 0x18, 0x66, 0x7E, 0x42, random.randrange(256) & 0x7E]) for _ in range(8)] for _ in range(400)]
tests += [[0xFF] + [0x81 | (random.randrange(256) & 0x7E) for _ in range(6)] + [0xFF] for _ in range(300)]   # inverse boxes
tests += [[0x03] * 8, [0x01] * 8, [0x07, 0x03, 0x03, 0x03, 0x03, 0x03, 0x03, 0x07], [0x18] * 8]         # edge lines
for t in tests:
    got, want = run(t), conv(t)
    if got != want:
        bad += 1
        if bad <= 5: print('MISMATCH', [hex(x) for x in t], 'z80', [hex(x) for x in got], 'py', [hex(x) for x in want])
print('tested', len(tests), 'glyphs, mismatches', bad)
