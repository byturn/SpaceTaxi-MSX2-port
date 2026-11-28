import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import profile6502 as P
P.Sim.rd_joy = lambda self, a: 0x7F
s = P.Sim(1, 'idle'); s.tap = False
m = s.mem
last = -1
while s.frames < 1560:
    s.run(10**9, max_steps=2000)
    f = s.frames
    if f != last and 1520 <= f <= 1546 and f % 2 == 0:
        last = f
        # screen RAM at $0400 (40 cols); find the red laser column cells: char 0x5D / 0x5E ... print rows 2..20 cols 6..16 as hex of any non-space
        taxi = (m[0xD000], m[0xD001], m[0x7197])
        rows = []
        for r in range(0, 25):
            line = ''.join('%02X ' % m[0x400 + r*40 + c] if m[0x400 + r*40 + c] not in (0x20,) else '.. ' for c in range(0, 16))
            rows.append(line)
        bars = sorted((r, c) for r in range(25) for c in range(40) if m[0x400 + r*40 + c] in (0x5D, 0x5E, 0x62, 0x60, 0x61, 0x63))
        cols = sorted(set(c for r, c in bars))
        print('frame', f, 'taxi x,y', taxi[:2], 'ptr %02X' % m[0x7F8], 'frozen', m[0x7164], 'bar cols', cols, 'rows', [ (c, min(r for r,cc in bars if cc==c), max(r for r,cc in bars if cc==c)) for c in cols])
