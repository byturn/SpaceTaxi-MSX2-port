"""Force passenger/landing states in the running game and measure loop cost (complements profile6502.py)."""
import sys, os, collections
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import profile6502 as P

s = P.Sim(1, 'idle')
s.joy_bits = lambda: 0x1F          # no input
s.run(30)                          # get into the main loop
m = s.mem
rep = collections.defaultdict(list)

def place_on_pad(p):
    rec = 0x7D0A + (p - 1) * 8
    x1 = (m[rec] << 8) | m[rec + 1]; x2 = (m[rec + 2] << 8) | m[rec + 3]
    tx = (x1 + x2) // 2 + 24 - 6; ty = m[rec + 4] + 50 - 22
    m[0x71A7] = tx & 255; m[0x718D] = (m[0x718D] & ~1) | (tx >> 8); m[0x71A8] = ty
    m[0x7175] = tx & 255; m[0x7185] = (m[0x7185] & ~1) | (tx >> 8); m[0x717D] = ty
    for a in (0x714C, 0x714D, 0x714E, 0x714F): m[a] = 0
    m[0x7197] = 0xC1                # gear down, facing right
    m[0x7D8E] = p                   # landing accepted on this pad

for walk in range(0, 10):
    for pad in (1, 5):
        place_on_pad(pad)
        m[0x7163] = walk
        m[0x71CD] = 1 if walk else 0
        n0 = len(s.loops)
        s.run(len(s.loops) + 40)
        for w, f, pas, cyc in s.loops[n0:]:
            rep[(w, f)].append(cyc)
        print(f'forced WALK={walk} pad={pad}: loops {len(s.loops)-n0}, events {dict(s.hits)}', flush=True)

print('--- per (WALK, FROZEN): n median max ---')
for k in sorted(rep):
    v = sorted(rep[k]); print(k, len(v), v[len(v)//2], v[-1])
print('LANDED_PAD', m[0x7150], 'NUMUSD', m[0x715C])
