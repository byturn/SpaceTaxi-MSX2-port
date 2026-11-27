"""Static analysis of the Space Taxi 6502 code, to scope the 6502->Z80 translation.
Writes docs/translate_analysis.txt.  Usage: python -I analyze.py"""
import os, sys, collections
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from c64img import *

OUT = os.path.join(HERE, '..', '..', 'docs', 'translate_analysis.txt')
LAB = labels()


def nm(a):
    return '%04X%s' % (a, (' ' + LAB[a]) if a in LAB else '')


def region(a):
    if a < 0x100: return 'zp'
    if a < 0x200: return 'stack'
    if a < 0x400: return 'sys'
    if 0x400 <= a < 0x800: return 'screen'
    if 0xD000 <= a < 0xD400: return 'VIC'
    if 0xD400 <= a < 0xD800: return 'SID'
    if 0xD800 <= a < 0xDC00: return 'colorram'
    if 0xDC00 <= a < 0xDE00: return 'CIA'
    if 0xE000 <= a: return 'kernal'
    return 'ram'


def main():
    mem = image('A')
    roots = [0x4000] + [mem[a + 1] | mem[a + 2] << 8 for a in range(0x4000, 0x4060, 3) if mem[a] == 0x4C]
    roots += [0x5E9F] + [int(x, 16) for x in open(os.path.join(GHS, 'entries.txt')).read().split()]
    roots += [a for a in LAB if ENGINE_START <= a < 0x7130 and a in LAB and False]
    code, notes = discover(mem, roots, ENGINE_START, ENGINE_END)
    L = []
    P = L.append
    P('# Space Taxi engine (TAXI_CMD $4000-$752F) static analysis')
    P('roots: %d, instructions: %d, code bytes: %d' % (len(roots), len(code), sum(i.size for i in code.values())))
    P('')
    kinds = collections.Counter(n[0] for n in notes if n[0] != 'rts')
    P('notes: ' + str(dict(kinds)))
    for k, a, x in notes:
        if k in ('indjmp', 'badop', 'outside'):
            P('  %s at %s -> %s' % (k, nm(a), ('%04X' % x) if x is not None else ''))
    P('')
    # hardware / system accesses
    acc = collections.defaultdict(collections.Counter)
    store_abs = collections.Counter()
    for a, i in code.items():
        if i.mode in ('abs', 'abx', 'aby', 'zp', 'zpx', 'zpy') and i.arg is not None and i.op not in ('JSR', 'JMP'):
            r = region(i.arg)
            kind = 'W' if i.op in ('STA', 'STX', 'STY', 'INC', 'DEC', 'ASL', 'LSR', 'ROL', 'ROR') else 'R'
            acc[r][(i.arg, kind)] += 1
            if kind == 'W' and r == 'ram':
                store_abs[i.arg] += 1
        if i.op == 'JSR' and i.tgt >= 0xE000:
            acc['kernal_call'][(i.tgt, 'C')] += 1
        if i.op == 'JSR' and not ENGINE_START <= i.tgt < ENGINE_END:
            acc['call_outside'][(i.tgt, 'C')] += 1
    for r in ('VIC', 'SID', 'CIA', 'colorram', 'screen', 'sys', 'kernal', 'kernal_call', 'call_outside', 'stack'):
        if r in acc:
            P('[%s]' % r)
            for (a, k), n in sorted(acc[r].items()):
                P('  %s %s x%d' % (nm(a), k, n))
            P('')
    # zero page usage
    zp = sorted(a for (a, k) in acc['zp'])
    P('[zero page] %d distinct addresses: %s' % (len(set(zp)), ' '.join('%02X' % a for a in sorted(set(zp)))))
    P('')
    # stack tricks
    P('[stack tricks]')
    for a in sorted(code):
        i = code[a]
        if i.op in ('PHA', 'PHP', 'PLA', 'PLP', 'TSX', 'TXS'):
            pass
    ts = [a for a in sorted(code) if code[a].op in ('TSX', 'TXS')]
    P('  TSX/TXS at: ' + ' '.join(nm(a) for a in ts))
    # RTS dispatch: PHA PHA RTS sequences
    for a in sorted(code):
        if code[a].op == 'RTS' and a - 1 in code and code[a - 1].op == 'PHA':
            P('  PHA;RTS dispatch at %s' % nm(a))
    P('')
    # self-modification: stores into the engine area
    P('[writes into the engine area $4000-$752F (variables embedded in the code/data image)]')
    cw = sorted(a for a in store_abs if ENGINE_START <= a < ENGINE_END)
    P('  %d addresses: %s' % (len(cw), ' '.join('%04X' % a for a in cw)))
    # which are inside instruction bytes?
    inside = []
    for a in cw:
        for ia, i in code.items():
            if ia < a < ia + i.size:
                inside.append((a, ia))
    P('  of which INSIDE an instruction (real self-modifying code): %s' % ' '.join('%04X(in %04X)' % x for x in inside))
    P('')
    P('[writes to RAM above the engine, $7530-$CFFF]')
    hi = sorted(a for a in store_abs if a >= ENGINE_END)
    P('  ' + ' '.join('%04X' % a for a in hi))
    P('')
    # opcodes histogram
    h = collections.Counter(i.op for i in code.values())
    P('[opcode histogram] ' + ' '.join('%s:%d' % kv for kv in h.most_common()))
    P('[addressing modes] ' + ' '.join('%s:%d' % kv for kv in collections.Counter(i.mode for i in code.values()).most_common()))
    unused = [a for a in range(ENGINE_START, ENGINE_END) if not any(a in range(i.a, i.a + i.size) for i in [code.get(a)] if i)]
    # coverage: bytes not part of discovered code
    cov = bytearray(ENGINE_END - ENGINE_START)
    for a, i in code.items():
        for k in range(i.size):
            cov[a - ENGINE_START + k] = 1
    P('[coverage] code %d / data-or-unreached %d bytes' % (sum(cov), len(cov) - sum(cov)))
    # level modules: hook code
    P('')
    P('# Level modules: hook code reachable from the hook slots (%s)' % ' '.join('%04X' % a for a in HOOK_SLOTS))
    tot = 0
    for lv in LEVELS:
        m = image(lv)
        r = []
        for s in HOOK_SLOTS:
            if m[s] == 0x4C:
                r.append(m[s + 1] | m[s + 2] << 8)
        c2, n2 = discover(m, r, MOD_START, MOD_END, stop_at=())
        outs = sorted(set(a for k, a, x in n2 if k == 'outside'))
        ext = collections.Counter(i.tgt for i in c2.values() if i.op in ('JSR', 'JMP') and i.mode == 'abs' and not MOD_START <= i.tgt < MOD_END)
        hw = collections.Counter(i.arg for i in c2.values() if i.arg is not None and i.mode in ('abs', 'abx', 'aby') and (i.arg >= 0xD000 or 0x400 <= i.arg < 0x800))
        P('  %s: hook targets %s, %d instructions, %d bytes; ext calls %s; screen/hw refs %s%s' % (
            lv, ' '.join('%04X' % a for a in r), len(c2), sum(i.size for i in c2.values()),
            ' '.join('%s x%d' % (nm(a), n) for a, n in sorted(ext.items())),
            ' '.join('%04X x%d' % (a, n) for a, n in sorted(hw.items())),
            ' IND-JMP' if any(k == 'indjmp' for k, a, x in n2) else ''))
        tot += sum(i.size for i in c2.values())
    P('  total hook code bytes over 25 levels: %d' % tot)
    open(OUT, 'w', encoding='utf-8').write('\n'.join(L) + '\n')
    print('wrote', OUT)
    print('\n'.join(L[:12]))


main()
