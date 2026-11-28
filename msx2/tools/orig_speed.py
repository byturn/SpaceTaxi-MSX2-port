"""Original (py65) speed per level: 6502 cycles of the main loop body between two frame waits ($404B), like difftest --mods (module of each level loaded over the running game).
A wait that follows a segment of s cycles takes max(1, ceil(s / frame)) frames (PAL 19656 cycles, NTSC 17030).   Usage: python -I orig_speed.py [iterations per level]"""
import sys, os, collections, math
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, 't6502'))
from c64img import *
import difftest as D

N = int(sys.argv[1]) if len(sys.argv) > 1 else 60
env = D.Env()
s6 = D.Side6502(env)
mpu = s6.mpu
cnt = 0; in_main = False; last_cyc = 0
segs = []; cur = None; iters = 0; li = 0; skip = 8
res = {}
def load_module(L):
    a0, dd = load_prg('TAXI_MOD_' + L)
    for q, b in enumerate(dd): s6.wr(a0 + q, b)
    s6.wr(0x71CF, 9)
    env.level = L
while li < 25:
    pc = mpu.pc
    if pc == D.MAIN_LOOP:
        if not in_main:
            in_main = env.in_main = True
            load_module(LEVELS[0]); iters = 0; segs = []; last_cyc = mpu.processorCycles
        iters += 1
        if iters % N == 0:
            res[LEVELS[li]] = segs[skip:]
            li += 1
            if li >= 25: break
            load_module(LEVELS[li]); segs = []
            last_cyc = mpu.processorCycles
            continue
    if pc in D.EVENTS:
        name = D.EVENTS[pc]
        if name == 'plat_wait_vblank' and in_main:
            segs.append(mpu.processorCycles - last_cyc)
        D.handle_event(name, s6, env)
        s6.do_return()
        if name == 'plat_wait_vblank': last_cyc = mpu.processorCycles
        s6.writes.clear()
        continue
    if pc in D.HOOKS:
        pass
    mpu.step(); cnt += 1
    if cnt & 0xFFFF == 0: s6.writes.clear()
    if cnt > 40_000_000: break
print('level  waits  avg_cycles  max   PAL frames/wait  NTSC   iterations/s PAL (2 waits per iteration)')
for L, sg in res.items():
    if not sg: continue
    avg = sum(sg) / len(sg)
    fp = sum(max(1, math.ceil(x / 19656)) for x in sg) / len(sg)
    fn = sum(max(1, math.ceil(x / 17030)) for x in sg) / len(sg)
    print('%s %5d %9.0f %7d   %.2f   %.2f   %.1f' % (L, len(sg), avg, max(sg), fp, fn, 50 / (2 * fp)))
