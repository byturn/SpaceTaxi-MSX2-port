import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import profile6502 as P
P.Sim.rd_joy = lambda self, a: 0x7F
s = P.Sim(1, 'idle'); s.tap = False
m = s.mem
last = -1
while s.frames < 1560:
    s.run(10**9, max_steps=2000)
    f = s.frames
    if f != last and 1520 <= f <= 1560 and f % 2 == 0:
        last = f
        sp, bg = s.collide()
        print('frame', f, 'taxi', (m[0xD000], m[0xD001]), 'bg collision bits %02X' % bg, 'frozen', m[0x7164])
        if f in (1534, 1546):
            for r in range(2, 10):
                print(' r%d' % r, ' '.join('%02X' % m[0x400 + r*40 + c] for c in range(0, 14)))
