import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import profile6502 as P
P.Sim.rd_joy = lambda self, a: 0x7F
s = P.Sim(1, 'idle'); s.tap = False
m = s.mem
it=[0]; fz=[None]; first=[None]
def w(a,v):
    if v in (0x91,0x92,0x93) and first[0] is None and s.in_main: first[0]=it[0]; print('first laser at iter',it[0],'frame',s.frames)
    return v
m.subscribe_to_write(range(0x400,0x7E8), w)
last=None
while s.frames < 1700 and it[0]<400:
    s.run(10**9, max_steps=1)
    if s.mpu.pc==0x5F40 and s.in_main:
        it[0]+=1
        f=m[0x7164]
        if f!=fz[0]: print('iter',it[0],'frame',s.frames,'frozen',f); fz[0]=f
