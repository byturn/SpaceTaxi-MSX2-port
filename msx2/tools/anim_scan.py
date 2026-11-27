"""Which levels animate the charset? For every level: run the original with py65, snapshot the charset ($2800-$2FFF) after each main loop iteration and report,
per changed glyph, the distinct shapes it takes and the order they cycle in."""
import sys, os, string
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import profile6502 as P

def one(L, iters):
    s = P.Sim(1, 'idle')
    def hover():
        m = s.mem
        vy = (m[0x714F] << 8 | m[0x714E]); vy = vy - 65536 if vy > 32767 else vy
        return 0x1E if vy > 0x30 else 0x1F
    s.joy_bits = hover
    s.run(5)
    m = s.mem
    a, d = P.prg('TAXI_MOD_' + L)
    m[a:a + len(d)] = list(d)
    m[0x71CF] = 9
    n0 = len(s.loops)
    seq = {}
    for k in range(iters):
        s.run(n0 + k + 1, max_steps=4_000_000)
        snap = bytes(s.mem[0x2800:0x3000])
        for g in range(256):
            v = snap[g * 8:g * 8 + 8]
            q = seq.setdefault(g, [])
            if not q or q[-1][0] != v: q.append((v, k))
    res = {g: q for g, q in seq.items() if len(q) > 1}
    return res

letters = sys.argv[1] if len(sys.argv) > 1 else string.ascii_uppercase[:25]
iters = int(sys.argv[2]) if len(sys.argv) > 2 else 120
for L in letters:
    r = one(L, iters)
    out = []
    for g, q in sorted(r.items()):
        shapes = []
        for v, k in q:
            if v not in shapes: shapes.append(v)
        out.append('%02X:%d shapes/%d changes (first at %d)' % (g, len(shapes), len(q) - 1, q[1][1]))
    print(L, len(r), 'animated glyphs;', '; '.join(out[:12]), flush=True)
