import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import profile6502 as P
P.Sim.rd_joy = lambda self, a: 0x7F
s = P.Sim(1, 'idle'); s.tap = False
m = s.mem
last = -1
out = []
while s.frames < 1700:
    s.run(10**9, max_steps=2000)
    f = s.frames
    if f != last and f >= 1490 and f % 4 == 0:
        last = f
        out.append((f, m[0x7169], m[0x4740], m[0x40]*256+m[0x3F], m[0xD000], m[0xD001]))
for o in out: print('frame %d joy=%02X cnt=%d ptr=%04X x=%d y=%d' % o)
