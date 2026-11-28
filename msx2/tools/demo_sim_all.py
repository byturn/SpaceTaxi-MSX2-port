import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import profile6502 as P
P.Sim.rd_joy = lambda self, a: 0x7F
s = P.Sim(1, 'idle'); s.tap = False
m = s.mem
nxt=0
while s.frames < 35000:
    s.run(10**9, max_steps=3000)
    if s.frames>=nxt:
        nxt=s.frames+100
        print('%4d lvl=%d flag=%d walk=%d frozen=%d spr0=(%d,%d) pass=%d'%(s.frames//50,m[0x7215],m[0x721C],m[0x7163],m[0x7164],m[0xD000],m[0xD001],m[0x71CD]),flush=True)
