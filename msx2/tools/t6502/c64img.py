"""C64 memory image + 6502 decode/recursive-descent shared by the Space Taxi analysis and translator tools."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dis6502 import OPS, SIZE

HERE = os.path.dirname(os.path.abspath(__file__))
PRG = os.path.join(HERE, '..', '..', '..', 'disasm', 'prg')
GHS = os.path.join(HERE, '..', '..', '..', 'disasm', 'ghidra_scripts')
LEVELS = 'ABCDEFGHIJKLMNOPQRSTUVWXY'
ENGINE_START, ENGINE_END = 0x4000, 0x7530          # TAXI_CMD
MOD_START, MOD_END = 0x7530, 0x80E8                 # TAXI_MOD_x (3000 bytes)
HOOK_SLOTS = list(range(0x7D66, 0x7D76, 3))         # JMP slots in the level module (6 used)


def load_prg(name):
    d = open(os.path.join(PRG, name + '.prg'), 'rb').read()
    return d[0] | d[1] << 8, d[2:]


def image(level=None):
    """64 KB image with the engine, optionally one level module and the other fixed resources."""
    m = bytearray(65536)
    for name in ('TAXI_CHAR', 'TAXI_CMD', 'TAXI_VOICE', 'TAXI_VOC', 'TAXI_MUSIC'):
        a, d = load_prg(name)
        m[a:a + len(d)] = d
    if level:
        a, d = load_prg('TAXI_MOD_' + level)
        m[a:a + len(d)] = d
    return m


def labels():
    L = {}
    for fn in ('funcs.txt', 'vars.txt'):
        for ln in open(os.path.join(GHS, fn), encoding='utf-8'):
            p = ln.split()
            if len(p) >= 2:
                try:
                    L[int(p[0], 16)] = p[1]
                except ValueError:
                    pass
    return L


class Ins:
    __slots__ = ('a', 'op', 'mode', 'arg', 'size', 'b', 'tgt')

    def __repr__(s):
        return '%04X %s %s %s' % (s.a, s.op, s.mode, s.arg)


def decode(mem, a):
    op = mem[a]
    if op not in OPS:
        return None
    m, mode = OPS[op]
    n = SIZE[mode]
    i = Ins()
    i.a, i.op, i.mode, i.size, i.b, i.tgt = a, m, mode, n, bytes(mem[a:a + n]), None
    if mode == 'rel':
        i.arg = (a + 2 + (i.b[1] - 256 if i.b[1] > 127 else i.b[1])) & 0xFFFF
        i.tgt = i.arg
    elif n == 3:
        i.arg = i.b[1] | i.b[2] << 8
    elif n == 2:
        i.arg = i.b[1]
    else:
        i.arg = None
    if m in ('JSR', 'JMP') and mode == 'abs':
        i.tgt = i.arg
    return i


def discover(mem, roots, lo, hi, stop_at=(), kernal_ok=True):
    """recursive descent inside [lo,hi); returns (code dict, notes list). Calls outside [lo,hi) are recorded in notes."""
    code, notes, work = {}, [], list(roots)
    while work:
        a = work.pop()
        while True:
            if a in code or a in stop_at:
                break
            if not lo <= a < hi:
                notes.append(('outside', a, None))
                break
            i = decode(mem, a)
            if i is None:
                notes.append(('badop', a, mem[a]))
                break
            code[a] = i
            if i.op == 'JSR':
                work.append(i.tgt)
            elif i.op == 'JMP':
                if i.mode == 'ind':
                    notes.append(('indjmp', a, i.arg))
                else:
                    work.append(i.tgt)
                break
            elif i.mode == 'rel':
                work.append(i.tgt)
            if i.op in ('RTS', 'RTI', 'BRK'):
                if i.op == 'RTS':
                    notes.append(('rts', a, None))
                break
            a += i.size
    return code, notes
