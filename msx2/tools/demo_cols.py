import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import profile6502 as P
P.Sim.rd_joy = lambda self, a: 0x7F
s = P.Sim(1, 'idle'); s.tap = False
m = s.mem
cols=set(); it=0
while it<1500:
    s.run(10**9, max_steps=1)
    if s.mpu.pc==0x5F40 and s.in_main:
        it+=1
        for r in range(25):
            for c in range(40):
                if m[0x400+r*40+c] in (0x91,0x92,0x93): cols.add(c)
print(sorted(cols))
