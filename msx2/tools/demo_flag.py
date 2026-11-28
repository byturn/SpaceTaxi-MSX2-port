import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import profile6502 as P
P.Sim.rd_joy = lambda self, a: 0x7F
s = P.Sim(1, 'idle'); s.tap = False
m = s.mem
last=None
while s.frames < 1500:
    s.run(10**9, max_steps=2000)
    v=m[0x721C]
    if v!=last: print(s.frames,'flag',v,'seed %02X %02X'%(m[0x7171],m[0x7172])); last=v
