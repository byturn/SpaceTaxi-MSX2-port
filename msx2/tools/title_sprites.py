import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import profile6502 as P
P.Sim.rd_joy = lambda self, a: 0x7F
s = P.Sim(1, 'idle'); s.tap = False
m = s.mem
last=None; n=0
while s.frames < 1200:
    s.run(10**9, max_steps=1)
    w=m[0x7163]
    if w!=last:
        last=w
        print('frame',s.frames,'WALK',w,'ena %02X'%m[0xD015],'x',[m[0xD000+2*i] for i in range(8)],'y',[m[0xD001+2*i] for i in range(8)],'msb %02X'%m[0xD010],'prio %02X'%m[0xD01B],'ptr',['%02X'%m[0x7F8+i] for i in range(8)],'taxi7176',m[0x7176])
