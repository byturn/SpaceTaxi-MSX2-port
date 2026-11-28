import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import profile6502 as P
P.Sim.rd_joy = lambda self, a: 0x7F
s = P.Sim(1, 'idle'); s.tap = False
m = s.mem
seen={0x91:[],0x92:[],0x93:[]}; seq=[]
it=0
while it<400:
    s.run(10**9, max_steps=1)
    if s.mpu.pc==0x5F40 and s.in_main:
        it+=1
        st=tuple(bytes(m[0x2800+g*8:0x2800+g*8+8]) for g in (0x91,0x92,0x93))
        seq.append(st)
for g in range(3):
    d=[]
    for st in seq:
        if st[g] not in d: d.append(st[g])
    print('glyph %X distinct %d'%(0x91+g,len(d)))
    for b in d: print('  ',b.hex())
# changes per iteration
ch=sum(1 for a,b in zip(seq,seq[1:]) if a!=b)
print('iterations with a change',ch,'of',len(seq)-1)
print('period pattern', [seq.index(x) for x in seq[:1]], )
sh=[]
for st in seq[:40]: sh.append(tuple(i for i,b in enumerate([st[0],st[1],st[2]])))
# print first 24 states' glyph 0x91 hex
for st in seq[:24]: print(st[0].hex(), st[1].hex(), st[2].hex())
