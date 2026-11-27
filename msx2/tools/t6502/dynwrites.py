"""Record which RAM addresses the real game writes (engine variables, embedded cells, level-module cells), using the py65
profiling harness. Output: docs/dyn_writes.txt (engine area, level module area per level).
Usage: python -I dynwrites.py [loops]"""
import sys, os, collections
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..'))
import profile6502 as P

OUT = os.path.join(HERE, '..', '..', 'docs', 'dyn_writes.txt')


def run_one(letter, loops):
    s = P.Sim(1, 'idle')

    def hover():
        m = s.mem
        vy = (m[0x714F] << 8 | m[0x714E])
        vy = vy - 65536 if vy > 32767 else vy
        return 0x1E if vy > 0x30 else 0x1F
    s.joy_bits = hover
    s.run(5)
    if letter:
        a, d = P.prg('TAXI_MOD_' + letter)
        s.mem[a:a + len(d)] = list(d)
        s.mem[0x71CF] = 9
    w = set()
    s.mem.subscribe_to_write(range(0x4000, 0x8200), lambda a, v: (w.add(a), None)[1])
    s.run(len(s.loops) + loops, max_steps=3_000_000)
    return w


def main():
    loops = int(sys.argv[1]) if len(sys.argv) > 1 else 20
    eng, per = set(), {}
    for L in [None] + list('ABCDEFGHIJKLMNOPQRSTUVWXY'):
        try:
            w = run_one(L, loops)
        except Exception as e:
            print('level', L, 'failed:', e)
            continue
        per[L] = w
        eng |= {a for a in w if a < 0x7530}
        print(L, len(w), flush=True)
    lines = ['engine writes < $7530: %d addresses' % len(eng), ' '.join('%04X' % a for a in sorted(eng))]
    for L, w in per.items():
        mod = sorted(a for a in w if a >= 0x7530)
        lines.append('level %s module writes: %s' % (L, ' '.join('%04X' % a for a in mod)))
    open(OUT, 'w').write('\n'.join(lines) + '\n')
    print('wrote', OUT)


main()
