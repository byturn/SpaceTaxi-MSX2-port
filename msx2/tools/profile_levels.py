"""Per-level cost of the level-file code hooks: for each level, boot a fresh game, load TAXI_MOD_x over it
and measure MAIN_LOOP cost for ~25 iterations (a hover autopilot keeps the taxi alive)."""
import sys, os, string
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import profile6502 as P

def one(L):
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
    s.run(n0 + 25, max_steps=4_000_000)
    v = sorted(c for *_, c in s.loops[n0:])
    return len(v), (v[len(v) // 2] if v else None), (v[-1] if v else None)

letters = sys.argv[1] if len(sys.argv) > 1 else string.ascii_uppercase[:25]
for L in letters:
    print(L, one(L), flush=True)
