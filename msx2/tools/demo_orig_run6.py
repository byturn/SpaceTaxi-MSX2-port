import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import profile6502 as P
P.Sim.rd_joy = lambda self, a: 0x7F
s = P.Sim(1, 'idle'); s.tap = False
m = s.mem
last = -1
marks = {}
while s.frames < 4700:
    s.run(10**9, max_steps=2000)
    f = s.frames
    if f != last and f % 100 == 0:
        last = f
        print('frame', f, 'intro', m[0x721C], 'level', m[0x7215], 'taxi', (m[0xD000], m[0xD001]), 'hits', dict(s.hits), flush=True)
