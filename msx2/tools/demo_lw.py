import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import profile6502 as P
P.Sim.rd_joy = lambda self, a: 0x7F
s = P.Sim(1, 'idle'); s.tap = False
m = s.mem
seen={}
def w(a,v):
    if v in (0x91,0x92,0x93):
        k=s.mpu.pc
        seen[k]=seen.get(k,0)+1
        if seen[k]<=3: print("stack",["%02X"%m[0x100+s.mpu.sp+i] for i in range(1,9)]); print("frame",s.frames,"pc %04X"%k,"addr %04X"%a,"v %02X"%v)
    return v
m.subscribe_to_write(range(0x400,0x7E8), w)
while s.frames < 1520:
    s.run(10**9, max_steps=2000)
