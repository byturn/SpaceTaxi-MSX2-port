import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import profile6502 as P
s = P.Sim(1, 'idle'); s.tap = False; s.joy_bits = lambda: 0x1F
c = s.mpu
seen = {}
def trace(lo, hi):
    pcs = set()
    while s.frames < hi:
        s.run(10**9, max_steps=3000)
        if s.frames >= lo: pcs.add(c.pc)
    return pcs
a = trace(300, 330)
print(sorted(hex(x) for x in a)[:80])
b = trace(1100, 1133)
print(sorted(hex(x) for x in (b - a))[:80])
