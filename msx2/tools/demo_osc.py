import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import profile6502 as P
P.Sim.rd_joy = lambda self, a: 0x7F
s = P.Sim(1, 'idle'); s.tap = False
m = s.mem
vals=set()
while s.frames < 1480:
    s.run(10**9, max_steps=2000)
    if s.frames>=1440: vals.add(m[0xD41B])
print(vals)
