import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import profile6502 as P
P.Sim.rd_joy = lambda self, a: 0x7F
s = P.Sim(1, 'idle'); s.tap = False
m = s.mem
last = -1
prev = None
while s.frames < 1560:
    s.run(10**9, max_steps=2000)
    f = s.frames
    if f != last and f >= 1440:
        last = f
        bars = {}
        for r in range(25):
            for c in range(40):
                if m[0x400 + r*40 + c] in (0x91, 0x92, 0x93):
                    bars.setdefault(c, []).append(r)
        st = {c: (min(v), max(v)) for c, v in bars.items()}
        if st != prev:
            print('frame', f, 'seed', m[0x7171], m[0x7172], 'ptr %04X' % (m[0x40]*256+m[0x3F]), st)
            prev = st
