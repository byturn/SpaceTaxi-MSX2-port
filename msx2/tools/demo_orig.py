"""Title screen walker in the ORIGINAL: log (frame, x, walk, tmr) to see whether it walks steadily."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import profile6502 as P
s = P.Sim(1, 'idle')
s.tap = False
s.joy_bits = lambda: 0x1F
log = []
last = None
for k in range(4000):
    s.run(10**9, max_steps=2000)
    m = s.mem
    row = (s.frames, m[0x7176], m[0x7163], m[0x715D])
    if row[1:] != last:
        log.append(row); last = row[1:]
    if s.frames > 3600: break
print(len(log))
prev = None
out = []
for f, x, w, t in log:
    out.append((f, x, w))
print(out[:150])
