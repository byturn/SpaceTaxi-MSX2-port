import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import profile6502 as P
P.Sim.rd_joy = lambda self, a: 0x7F
s = P.Sim(1, 'idle'); s.tap = False
m = s.mem
n=0
while s.frames < 1480 and n<60:
    s.run(10**9, max_steps=1)
    if s.frames>=1440 and s.cpu.pc==0x416A:
        n+=1; print(s.frames, '%02X %02X'%(m[0x7171],m[0x7172]))
