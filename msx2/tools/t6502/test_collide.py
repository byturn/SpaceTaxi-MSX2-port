"""Check the Z80 software collision (src/collide.asm, resident core, run in z80sim) against the pixel based Python reference on random states
(sprite positions / pointers / multicolor flags, random screen and character RAM).  Usage: python -I test_collide.py [n]"""
import os, sys, re, random
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(HERE, '..'))
from z80sim import Z80
from c64img import load_prg
BUILD = os.path.join(HERE, '..', '..', 'build')
SRC = os.path.join(HERE, '..', '..', 'src')
syms = {}
for ln in open(os.path.join(BUILD, 'core.sym')):
    m = re.match(r'([A-Za-z_][A-Za-z0-9_.]*):\s*EQU\s+0x([0-9A-Fa-f]+)', ln, re.I)
    if m: syms[m.group(1)] = int(m.group(2), 16)
eq = {}
for fn in ('memmap.inc', 'plat_equ.inc'):
    for ln in open(os.path.join(SRC, fn)):
        m = re.match(r'([A-Za-z_][A-Za-z0-9_]*)\s+equ\s+(0x[0-9A-Fa-f]+|\d+)', ln)
        if m: eq[m.group(1)] = int(m.group(2), 0)
for fn in ('plat_equ.inc',):
    for ln in open(os.path.join(SRC, fn)):
        m = re.match(r'([A-Za-z_][A-Za-z0-9_]*)\s+equ\s+PV\s*\+\s*(0x[0-9A-Fa-f]+|\d+)', ln)
        if m: eq[m.group(1)] = eq['PV'] + int(m.group(2), 0)
PV, VIC, SCR, CHR = eq['PV'], eq['VIC'], eq['SCR'], eq['CHR']
rom = open(os.path.join(BUILD, 'spacetaxi.rom'), 'rb').read()
core = rom[0:0x4000]
coll = rom[9 * 0x4000:10 * 0x4000]
chars = load_prg('TAXI_CHAR')[1]
spri = load_prg('TAXI_SPRI')[1]
setK = load_prg('SPRITES_K')[1]


# ---------------- reference (same rules as difftest.collide)
def ref(c64):
    rd = lambda a: c64[a & 0xFFFF]

    def pix(i):
        if not (rd(0xD015) >> i) & 1: return set()
        X = rd(0xD000 + 2 * i) | (((rd(0xD010) >> i) & 1) << 8)
        Y = rd(0xD001 + 2 * i)
        base = rd(0x7F8 + i) * 64
        mc = (rd(0xD01C) >> i) & 1
        px = set()
        for r in range(21):
            w = (rd(base + r * 3) << 16) | (rd(base + r * 3 + 1) << 8) | rd(base + r * 3 + 2)
            if not w: continue
            if mc:
                for k in range(12):
                    if (w >> (22 - 2 * k)) & 3:
                        px.add((X - 24 + 2 * k, Y - 50 + r)); px.add((X - 24 + 2 * k + 1, Y - 50 + r))
            else:
                for k in range(24):
                    if (w >> (23 - k)) & 1: px.add((X - 24 + k, Y - 50 + r))
        return px
    sp = [pix(i) for i in range(8)]

    def bg(x, y):
        if not (0 <= x < 320 and 0 <= y < 200): return 0
        ch = rd(0x400 + (y >> 3) * 40 + (x >> 3))
        return (rd(0x2800 + ch * 8 + (y & 7)) >> (7 - (x & 7))) & 1
    ss = sb = 0
    for i in range(8):
        if not sp[i]: continue
        if any(bg(x, y) for x, y in sp[i]): sb |= 1 << i
        for j in range(i + 1, 8):
            if sp[j] and not sp[i].isdisjoint(sp[j]): ss |= (1 << i) | (1 << j)
    return ss, sb


def one(rng, hazard):
    c64 = bytearray(65536)
    c64[0x2800:0x2800 + 2048] = chars[:2048]
    c64[0x3000:0x3000 + len(spri)] = spri
    c64[0x2000:0x2000 + len(setK)] = setK
    # random screen: mostly blank, some solid / random chars
    for off in range(1000):
        c64[0x400 + off] = rng.choice([0x20, 0x20, 0x20, 0x20, 0x66, 0x60, 0x62, rng.randrange(256)])
    # make some chars solid / lines so collisions happen
    for _ in range(40):
        c64[0x2800 + rng.randrange(256) * 8 + rng.randrange(8)] = rng.choice([0xFF, 0x00, 0x18, 0x81])
    c64[0xD015] = 0
    c64[0xD010] = 0
    c64[0xD018] = 0x1A
    n = rng.randrange(1, 6)
    cx, cy = rng.randrange(40, 300), rng.randrange(60, 220)
    for i in rng.sample(range(8), n):
        c64[0xD015] |= 1 << i
        x = cx + rng.randrange(-30, 30)
        if rng.random() < 0.1: x = rng.randrange(0, 24)               # left edge / negative screen x
        if rng.random() < 0.1: x = rng.randrange(330, 360)            # right edge, msb
        c64[0xD000 + 2 * i] = x & 0xFF
        if x > 255: c64[0xD010] |= 1 << i
        c64[0xD001 + 2 * i] = (cy + rng.randrange(-24, 24)) & 0xFF
        if hazard and rng.random() < 0.5: c64[0x7F8 + i] = 0x80 + rng.randrange(12)
        else: c64[0x7F8 + i] = rng.choice([0xC0, 0xC1, 0xDC, 0xDD] + list(range(0xC2, 0xD9)))
        if rng.random() < 0.6: c64[0xD01C] |= 1 << i
    return c64


def run_z80(c64, spr_set):
    mem = bytearray(65536)
    mem[0x4000:0x8000] = core
    mem[0x8000:0x8000 + len(coll)] = coll
    z = Z80(mem)
    z.rec = False
    for k in range(0x40): mem[VIC + k] = c64[0xD000 + k]
    for k in range(1024): mem[SCR + k] = c64[0x400 + k]
    for k in range(1024): mem[SCR + 0x3F8 + (k if k < 8 else 0)] = c64[0x7F8 + (k if k < 8 else 0)]
    for k in range(2048): mem[CHR + k] = c64[0x2800 + k]
    mem[eq['spr_set']] = spr_set
    mem[eq['coll_valid']] = 0
    mem[eq['cv_sbm']] = 0xFF
    res = []
    for name in ('hw_rd_collide_ss', 'hw_rd_collide_sb'):
        z.sp = 0xF2F0
        z.push(0xFFF0)
        z.pc = syms[name]
        z.a, z.f = 0x5A, 0x01
        n = 0
        while z.pc != 0xFFF0:
            z.step(); n += 1
            assert n < 3_000_000, 'runaway'
        assert z.a is not None and z.f & 1 == 1, 'carry not preserved'
        res.append(z.a)
    return res[0], res[1], n


def main():
    cnt = int(sys.argv[1]) if len(sys.argv) > 1 and sys.argv[1].isdigit() else 200
    rng = random.Random(7)
    bad = 0
    hits = [0, 0]
    for t in range(cnt):
        haz = t % 3 == 0
        c64 = one(rng, haz)
        want = ref(c64)
        got = run_z80(c64, 5 if haz else 0)
        hits[0] += want[0] != 0
        hits[1] += want[1] != 0
        if (got[0], got[1]) != want:
            bad += 1
            if bad <= 6:
                print('MISMATCH #%d ss/sb want %02X/%02X got %02X/%02X' % (t, want[0], want[1], got[0], got[1]),
                      ['%02X:%02X' % (i, c64[0x7F8 + i]) for i in range(8) if c64[0xD015] >> i & 1],
                      'mc=%02X' % c64[0xD01C])
    print('tested', cnt, 'states (%d with ss hits, %d with sb hits), mismatches %d' % (hits[0], hits[1], bad))


main()
