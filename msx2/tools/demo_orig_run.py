"""Original: play the demo (joystick idle value 0x7F) and log the taxi (VIC sprite 0) every 25 frames -> does the demo crash?"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import profile6502 as P
P.Sim.rd_joy = lambda self, a: 0x7F
s = P.Sim(1, 'idle'); s.tap = False
m = s.mem
last = -1
out = []
while s.frames < 2600:
    s.run(10**9, max_steps=2000)
    f = s.frames
    if f != last and f % 25 == 0:
        last = f
        out.append((f, m[0xD000], m[0xD001], m[0x7F8], m[0x7163], m[0x721C], m[0x7215]))
for o in out: print('frame %d x=%d y=%d ptr=%02X walk=%d intro=%d level=%d' % o)
