"""Lock-step differential test: original 6502 code (py65) versus the translated Z80 code (z80sim) on the same scripted environment.
After every 6502 instruction the Z80 runs to the label of the next 6502 pc; A/X/Y, the live flags and the memory writes
(mapped back to C64 addresses) are compared. Platform calls (KERNAL, waits, music, hooks, hardware reads) are events handled in Python on both sides.
Usage: python -I difftest.py [max_instructions] [--noasm]"""
import sys, os, json, subprocess, collections, re
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from c64img import *
import tz80
from z80sim import Z80, S_, Z_, C_
from py65.devices.mpu6502 import MPU
from py65.memory import ObservableMemory

SRC = os.path.join(HERE, '..', '..', 'src')
DOCS = os.path.join(HERE, '..', '..', 'docs')

# ----------------------------------------------------------------------------- Z80 test memory layout (c64 start, c64 end, z80 base)
LAY = [('ZP', 0x0000, 0x0100, 0xE000), ('SYS1', 0x0270, 0x0298, 0xE100), ('SYS2', 0x033C, 0x0340, 0xE130), ('LD0', 0x0900, 0x0910, 0x0900),
       ('LD1', 0x1770, 0x1780, 0x1770), ('VIC', 0xD000, 0xD040, 0xE200), ('SID', 0xD400, 0xD420, 0xE240), ('CIA', 0xDC00, 0xDC10, 0xE260),
       ('MUS', 0xCB00, 0xCC00, 0xE300), ('SCR', 0x0400, 0x0800, 0xE400), ('COL', 0xD800, 0xDC00, 0xE800), ('VARB', 0x7100, 0x7300, 0xEC00),
       ('LVP', 0x7D00, 0x8100, 0xEE00), ('CHR', 0x2800, 0x3000, 0xF400),
       ('TITLE', 0x9000, 0x9800, 0xCE00), ('LOGO', 0xC600, 0xCE00, 0xD600), ('MUS2', 0xCE00, 0xD000, 0xDE00)]       # C64 data blocks relocated away from the test code image
base = 0xFC00
for k, (s, e) in enumerate(tz80.EMB):
    LAY.append(('EMB%d' % k, s, e, base))
    base += e - s
assert base < 0xFE80, hex(base)
CODE_ORG = 0x7D00
STACK_LO = 0xFE80
CODE_END = 0xCE00          # the test code image must end below the relocated title/logo data (checked after the build)
EVENTS = {0x404B: 'plat_wait_vblank', 0x4101: 'plat_delay', 0x4033: 'plat_raster_off', 0x4092: 'plat_sid_init', 0x44CF: 'plat_wait_song', 0x44E1: 'plat_stop_music',
          0x9802: 'voice_speak', 0xCB00: 'music_play_sel', 0xCB02: 'music_play', 0xCC00: 'music_init'}
EVENTS.update({a: n for a, n in tz80.EXT.items() if a >= 0xFF00})
HOOKS = {0x7D66: 'hook_66', 0x7D69: 'hook_69', 0x7D6C: 'hook_6C', 0x7D6F: 'hook_6F', 0x7D72: 'hook_72', 0x7D75: 'hook_75'}
MAIN_LOOP = 0x5F40
IGN6 = {0x5D3D, 0x473C, 0x473D, 0x473E}          # drive-check enable cell (the drive check is skipped in the port)


def build_asm():
    text = open(os.path.join(SRC, 'game.asm')).read() + open(os.path.join(SRC, 'levels.asm')).read()
    t2 = re.sub(r';[^\n]*', '', text)
    ext = set(re.findall(r'\b(?:call|jp)(?: [a-z]+,)? *([a-z_][a-z0-9_]*)\b', t2, re.I))
    defined = set(re.findall(r'^([A-Za-z_][A-Za-z0-9_]*):', t2, re.M))
    ext = sorted(e for e in ext if e not in defined and e not in ('hl', 'nz', 'z', 'nc', 'c', 'p', 'm'))
    st = ['; difftest stub', '        DEFINE NO_RAMIMG']
    for n, s, e, b in LAY:
        st.append('%s equ 0x%04X' % (n, b))
    st += ['        org 0x%04X' % CODE_ORG, '        include "game.asm"', '        include "levels.asm"']
    st += ['%s: ret' % e for e in ext]
    open(os.path.join(SRC, 'test_stub.asm'), 'w').write('\n'.join(st) + '\n')
    sym = os.path.join(SRC, '..', 'build_test.sym')
    raw = os.path.join(SRC, '..', 'build_test.bin')
    r = subprocess.run([r'D:\MSX\__work\sjasmplus\sjasmplus.exe', '--nologo', '--raw=' + raw, '--sym=' + sym, 'test_stub.asm'], cwd=SRC, capture_output=True, text=True)
    if 'Errors: 0' not in r.stdout + r.stderr:
        print(r.stdout[-2000:], r.stderr[-500:])
        raise SystemExit('assembly failed')
    syms = {}
    for ln in open(sym):
        m = re.match(r'([A-Za-z_][A-Za-z0-9_]*):?\s+equ\s+0x([0-9A-Fa-f]+)', ln, re.I)
        if m: syms[m.group(1)] = int(m.group(2), 16)
    return open(raw, 'rb').read(), syms


# ----------------------------------------------------------------------------- environment shared by both sides (each side owns an instance)
class Env:
    def __init__(self):
        self.frames = 0
        self.rng = 0x1234
        self.in_main = False
        self.name = b''
        self.level = None
        self.keys = collections.deque()

    def joy(self):
        if not self.in_main:
            self.reads = getattr(self, 'reads', 0) + 1
            # fire is tapped (alternating reads, so wait-for-release loops end) but only in the first frames, before the title animation
            # finishes (WALK 6 = demo mode); later pages (instructions, high scores) get taps from frame 400 on
            if 3 <= self.frames < 60 or self.frames >= 400:
                return 0xEF if self.reads % 6 < 3 else 0xFF
            return 0xFF
        pat = [0b11110, 0b10110, 0b11110, 0b10110, 0b11011, 0b11110, 0b11101, 0b11111, 0b01111, 0b11110]
        self.reads = getattr(self, 'reads', 0) + 1
        v = pat[(self.frames // 40) % len(pat)] | 0x10                  # direction bits from the pattern, fire is a short tap now and then
        if self.reads % 150 < 4: v &= ~0x10
        return 0xE0 | v

    def rnd(self):
        self.rng = (self.rng * 5 + 1) & 0xFFFF
        return (self.rng >> 5) & 0xFF


def prg(name):
    a, d = load_prg(name)
    return a, d


def sprite_pixels(rd, i):
    if not (rd(0xD015) >> i) & 1:
        return set()
    X = rd(0xD000 + 2 * i) | (((rd(0xD010) >> i) & 1) << 8)
    Y = rd(0xD001 + 2 * i)
    base = rd(0x7F8 + i) * 64
    if base < 0x2000 or base >= 0x4000: return set()          # real sprite data lives in $2000-$3FFF only (other pointers are leftovers of another level)
    mc = (rd(0xD01C) >> i) & 1
    px = set()
    for r in range(21):
        w = (rd(base + r * 3) << 16) | (rd(base + r * 3 + 1) << 8) | rd(base + r * 3 + 2)
        if not w: continue
        if mc:
            for k in range(12):
                if (w >> (22 - 2 * k)) & 3:
                    px.add((X - 24 + 2 * k, Y - 50 + r)); px.add((X - 24 + 2 * k + 1, Y - 50 + r))
        else:
            for k in range(24):
                if (w >> (23 - k)) & 1: px.add((X - 24 + k, Y - 50 + r))
    return px


def collide(rd):
    sp = [sprite_pixels(rd, i) for i in range(8)]
    d018 = rd(0xD018)
    scr, chb = ((d018 >> 4) & 15) * 0x400, ((d018 >> 1) & 7) * 0x800

    def bg(x, y):
        if not (0 <= x < 320 and 0 <= y < 200): return 0
        ch = rd(scr + (y >> 3) * 40 + (x >> 3))
        return (rd(chb + ch * 8 + (y & 7)) >> (7 - (x & 7))) & 1
    ss = sb = 0
    for i in range(8):
        if not sp[i]: continue
        if any(bg(x, y) for x, y in sp[i]): sb |= 1 << i
        for j in range(i + 1, 8):
            if sp[j] and not sp[i].isdisjoint(sp[j]): ss |= (1 << i) | (1 << j)
    return ss, sb


# ----------------------------------------------------------------------------- sides
class Side6502:
    def __init__(self, env):
        self.env = env
        self.mem = ObservableMemory()
        self.mpu = MPU(memory=self.mem)
        self.writes = []
        for n in ('TAXI_CMD', 'TAXI_MUSIC', 'TAXI_VOICE', 'TAXI_VOC', 'TAXI_CHAR', 'TAXI_SPRI'):
            a, d = prg(n)
            self.mem[a:a + len(d)] = list(d)
        m = self.mem
        m.subscribe_to_read(range(0xD019, 0xD01A), lambda a: 0x81)
        m.subscribe_to_read(range(0xD012, 0xD013), lambda a: env.frames & 0xFF)
        self.joylog = collections.OrderedDict()

        def rdjoy(a):
            v = env.joy()
            k = (self.mpu.pc, v)
            self.joylog[k] = self.joylog.get(k, 0) + 1
            return v
        m.subscribe_to_read(range(0xDC00, 0xDC01), rdjoy)
        m.subscribe_to_read(range(0xDC01, 0xDC02), lambda a: 0xFF)
        m.subscribe_to_read(range(0xD01E, 0xD01F), lambda a: collide(self.rd)[0])
        m.subscribe_to_read(range(0xD01F, 0xD020), lambda a: collide(self.rd)[1])
        m.subscribe_to_read(range(0xD41B, 0xD41C), lambda a: env.rnd())
        m.subscribe_to_write(range(0, 0x10000), lambda a, v: self.writes.append((a, v)))
        self.mpu.pc = 0x4000
        self.mpu.sp = 0xFD

    def rd(self, a): return self.mem[a & 0xFFFF]
    def wr(self, a, v): self.mem[a & 0xFFFF] = v
    @property
    def A(self): return self.mpu.a
    @property
    def X(self): return self.mpu.x
    @property
    def Y(self): return self.mpu.y
    def setA(self, v): self.mpu.a = v & 0xFF
    def setF(self, z=None, n=None, c=None):
        p = self.mpu.p
        for bit, val in ((2, z), (0x80, n), (1, c)):
            if val is not None: p = (p | bit) if val else (p & ~bit)
        self.mpu.p = p
    def ret_addr_next(self):
        m, c = self.mem, self.mpu
        ra = m[0x100 + ((c.sp + 1) & 0xFF)] | (m[0x100 + ((c.sp + 2) & 0xFF)] << 8)
        return ra + 1
    def do_return(self):
        m, c = self.mem, self.mpu
        c.pc = (m[0x100 + ((c.sp + 1) & 0xFF)] | (m[0x100 + ((c.sp + 2) & 0xFF)] << 8)) + 1
        c.sp = (c.sp + 2) & 0xFF


class Map:
    """C64 address <-> Z80 test-memory address"""
    def __init__(self):
        self.lay = LAY

    def to_z(self, a):
        for n, s, e, b in self.lay:
            if s <= a < e: return b + a - s
        return a

    def to_c(self, z):
        for n, s, e, b in self.lay:
            if b <= z < b + (e - s): return s + z - b
        return z


class Side80:
    def __init__(self, env, code, syms):
        self.env = env
        self.map = Map()
        self.syms = syms
        self.mem = bytearray(65536)
        self.mem[CODE_ORG:CODE_ORG + len(code)] = code
        self.z = Z80(self.mem)
        self.z.sp = 0xFFF0
        eng = image('A')
        self.mem[0x4000:0x7530] = eng[0x4000:0x7530]               # ROM identity image (engine)
        for n, s, e, b in LAY:                                      # RAM blocks: initial image from C64 memory
            if n in ('VARB', 'CHR') or n.startswith('EMB'):
                self.mem[b:b + e - s] = eng[s:e]
        for n in ('TAXI_MUSIC', 'TAXI_VOICE', 'TAXI_VOC', 'TAXI_CHAR', 'TAXI_SPRI'):           # same preload as the 6502 side
            a, d = prg(n)
            for i, b in enumerate(d):
                zz = self.map.to_z((a + i) & 0xFFFF)
                if not CODE_ORG <= zz < CODE_END: self.mem[zz] = b
        self.z.pc = syms['il_4000']
        self.z.rec = True

    def rd(self, a): return self.mem[self.map.to_z(a & 0xFFFF)]
    def wr(self, a, v): self.mem[self.map.to_z(a & 0xFFFF)] = v & 0xFF
    @property
    def A(self): return self.z.a
    @property
    def X(self): return self.z.c
    @property
    def Y(self): return self.z.e
    def setA(self, v): self.z.a = v & 0xFF
    def setF(self, z=None, n=None, c=None):
        f = self.z.f
        for bit, val in ((Z_, z), (S_, n), (C_, c)):
            if val is not None: f = (f | bit) if val else (f & ~bit)
        self.z.f = f
    def ret_addr_next(self):
        ra = self.z.rw(self.z.sp)
        # return address -> 6502 address of the next instruction via the il_ label at that Z80 address
        return self.rev.get(ra)
    def do_return(self):
        self.z.pc = self.z.pop()


def handle_event(name, side, env, cpu6=None):
    """platform behaviour (same on both sides). Returns nothing; leaves registers/flags as the 6502 stubs would."""
    if name == 'plat_wait_vblank':
        env.frames += 1
    elif name in ('plat_delay', 'plat_raster_off', 'plat_sid_init', 'plat_wait_song', 'plat_stop_music', 'voice_speak', 'music_play_sel', 'music_play', 'music_init'):
        pass
    elif name == 'k_setnam':
        ptr = side.X | (side.Y << 8)
        env.name = bytes(side.rd(ptr + i) for i in range(side.A))
    elif name == 'k_load':
        nm = env.name.decode('latin1').upper().split(':')[-1].replace('/', '_')
        try:
            a, d = prg(nm)
        except Exception:
            side.setF(c=True)
            return
        for i, b in enumerate(d):
            if hasattr(side, 'z'):
                zz = side.map.to_z((a + i) & 0xFFFF)
                if CODE_ORG <= zz < CODE_END: continue       # voice/music data would overwrite the test code image
            side.wr(a + i, b)
        if nm.startswith('TAXI_MOD_'):
            env.level = nm[-1]
            if os.environ.get('DBG2') and not hasattr(side, 'z'): print('   loaded module', nm, 'at frame', env.frames, flush=True)
        side.setF(c=False)
        if hasattr(side, 'z'): side.z.c, side.z.e = (a + len(d)) & 0xFF, (a + len(d)) >> 8
        else: side.mpu.x, side.mpu.y = (a + len(d)) & 0xFF, (a + len(d)) >> 8
    elif name == 'k_getin':
        ra = side.ret_addr_next()
        v = 0x0D if ra == 0x5DFA else (env.keys.popleft() if env.keys else 0)
        side.setA(v)
        side.setF(z=(v == 0), n=bool(v & 0x80))
    elif name == 'k_stop':
        side.setA(0xFF)
        side.setF(z=False)
    elif name == 'k_save':
        side.setF(c=False)


def main():
    nmax = int(sys.argv[1]) if len(sys.argv) > 1 and sys.argv[1].isdigit() else 200000
    skipmenu = '--skipmenu' in sys.argv
    tz = json.load(open(os.path.join(DOCS, 'tz_map.json')))
    code, syms = build_asm()
    assert CODE_ORG + len(code) <= CODE_END, hex(CODE_ORG + len(code))
    env6, env8 = Env(), Env()
    s6 = Side6502(env6)
    s8 = Side80(env8, code, syms)
    s8.rev = {}
    for k, v in syms.items():
        if k.startswith('il_'): s8.rev[v] = int(k[3:], 16)
    z = s8.z
    live = {'engine': tz['engine']}
    for L in LEVELS:
        live[L] = tz['module' + L]
    inline = {syms['mapp']: 'mapp', syms['chr_mark']: 'chr_mark', syms['hw_rd_joy']: 'hw_rd_joy', syms['hw_rd_collide_ss']: 'ss',
              syms['hw_rd_collide_sb']: 'sb', syms['hw_rd_sid_rnd']: 'rnd'}
    ev_sym = {pc: syms[n] for pc, n in EVENTS.items() if n in syms}
    hook_sym = {pc: syms[n] for pc, n in HOOKS.items() if n in syms}
    sym2ev = {v: k for k, v in ev_sym.items()}
    sym2hook = {v: k for k, v in hook_sym.items()}

    def lbl(pc):
        if pc == 0x5EB3: return syms['il_5EB6']
        if pc in (0x4741, 0x476D, 0x5D3D): return syms['l_%04X' % pc]
        if pc in ev_sym: return ev_sym[pc]
        if pc in hook_sym: return hook_sym[pc]
        if 0x7530 <= pc < 0x80E8: return syms['im%s_%04X' % (env8.level, pc)]
        return syms['il_%04X' % pc]

    def liveinfo(pc):
        if 0x7530 <= pc < 0x80E8: return live[env8.level].get('%04X' % pc)
        return live['engine'].get('%04X' % pc)

    cbef = []
    skipped_c = []
    fl = []
    ztrace = collections.deque(maxlen=40)
    addr2sym = {}
    for k, v in syms.items():
        if k.startswith('il_') or k.startswith('im'): addr2sym.setdefault(v, k)

    def run80(target, limit=2000):
        """run Z80 until pc == target; inline platform calls (mapp, hardware reads) are served in Python"""
        n = 0
        while z.pc != target:
            if z.pc in inline:
                k = inline[z.pc]
                if k == 'mapp':
                    z.hl = s8.map.to_z(z.hl)
                elif k == 'hw_rd_joy': z.a = env8.joy()
                elif k == 'ss': z.a = collide(s8.rd)[0]
                elif k == 'sb': z.a = collide(s8.rd)[1]
                elif k == 'rnd': z.a = env8.rnd()
                z.pc = z.pop()
                continue
            ztrace.append(z.pc)
            z.step()
            n += 1
            if n > limit: raise SystemExit('Z80 did not reach %04X (pc=%04X) ' % (target, z.pc))

    def fail(msg, pc6):
        print('DIVERGENCE after %d instructions at 6502 pc=%04X (frames %d, level %s): %s' % (cnt, pc6, env6.frames, env8.level, msg))
        print('  6502 A=%02X X=%02X Y=%02X P=%02X pc=%04X' % (s6.mpu.a, s6.mpu.x, s6.mpu.y, s6.mpu.p, s6.mpu.pc))
        print('  Z80  A=%02X X=%02X Y=%02X F=%02X pc=%04X' % (z.a, z.c, z.e, z.f, z.pc))
        pp = s6.rd(0x61) | s6.rd(0x62) << 8
        print('  src ptr %04X: 6502 mem %02X, Z80 view %02X (z addr %04X); title file byte %02X' % (pp, s6.rd(pp), s8.rd(pp), s8.map.to_z(pp), load_prg('TAXI_TITLE')[1][pp - 0x9024] if 0x9024 <= pp < 0x97F4 else -1))
        p68 = s6.rd(0x68) | s6.rd(0x69) << 8
        print('  SRC_PTR %04X Y=%02X: 6502 mem %02X, Z80 view %02X (z %04X)' % (p68, s6.mpu.y, s6.rd(p68 + s6.mpu.y), s8.rd(p68 + s6.mpu.y), s8.map.to_z(p68 + s6.mpu.y)))
        p3f = s6.rd(0x3F) | s6.rd(0x40) << 8
        print('  DST_PTR(3F) %04X: 6502 mem %02X %02X %02X %02X | Z80 view %02X %02X %02X %02X' % (p3f, *[s6.rd(p3f + i) for i in range(4)], *[s8.rd(p3f + i) for i in range(4)]))
        print('  ZP 61..66  6502:', ' '.join('%02X' % s6.rd(0x61 + i) for i in range(6)), ' Z80:', ' '.join('%02X' % s8.rd(0x61 + i) for i in range(6)))
        print('  carry mismatches skipped (live carry, prev op in the fuse list):', ' '.join(skipped_c))
        print('  flags before each step (pc:6502P/Z80F):', ' '.join(fl))
        print('  carry before the step: 6502 %s, Z80 %s' % (cbef[0] if cbef else '?', cbef[1] if cbef else '?'))
        print('  VIC D000-D01F 6502:', ' '.join('%02X' % s6.rd(0xD000 + i) for i in range(0x20)))
        print('  VIC D000-D01F Z80 :', ' '.join('%02X' % s8.rd(0xD000 + i) for i in range(0x20)))
        print('  sprite ptrs 6502:', ' '.join('%02X' % s6.rd(0x7F8 + i) for i in range(8)), ' Z80:', ' '.join('%02X' % s8.rd(0x7F8 + i) for i in range(8)))
        print('  collide(6502 view)', collide(s6.rd), ' collide(Z80 view)', collide(s8.rd))
        print('  recent Z80 pcs:', ' '.join(addr2sym.get(x, '%04X' % x) for x in list(ztrace)[-16:]))
        print('  recent 6502 pcs:', ' '.join('%04X' % x for x in hist[-24:]))
        raise SystemExit(1)

    def check(pc_prev, skip_regs=False, skip_c=False):
        nonlocal cnt
        w6 = {}
        for a, v in s6.writes:
            if 0x100 <= a < 0x200 or a in IGN6: continue
            w6[a] = v
        w8 = {}
        for za, v in z.writes:
            if za >= STACK_LO: continue
            c = s8.map.to_c(za)
            if 0x4000 <= za < 0x7530 or (0x4000 <= c < 0x7530 and za == c):
                fail('Z80 wrote ROM image address %04X (value %02X): needs an EMB cell / mapping' % (za, v), pc_prev)
            if c in IGN6: continue
            w8[c] = v
        if 0x721C in w6 and os.environ.get('DBG'): print('LEVEL_INTRO_FLAG <-', w6[0x721C], 'by instruction at %04X frame %d' % (pc_prev, env6.frames))
        s6.writes.clear()
        z.writes.clear()
        if w6 != w8:
            diff = sorted(set(w6) ^ set(w8)) + sorted(a for a in set(w6) & set(w8) if w6[a] != w8[a])
            fail('memory writes differ: ' + ', '.join('%04X (6502 %s, Z80 %s)' % (a, ('%02X' % w6[a]) if a in w6 else '-', ('%02X' % w8[a]) if a in w8 else '-') for a in diff[:8]), pc_prev)
        if skip_regs: return
        if (s6.A, s6.X, s6.Y) != (z.a, z.c, z.e):
            fail('registers differ', pc_prev)
        li = liveinfo(s6.mpu.pc)
        if os.environ.get('DBG') and pc_prev in (0x44B0, 0x4080, 0x43D6): print('chk', '%04X' % pc_prev, 'li', li, 'P %02X F %02X' % (s6.mpu.p, z.f), 'skip_c', skip_c, flush=True)
        if li:
            lv = li['live']
            if lv & 2 and bool(s6.mpu.p & 2) != bool(z.f & Z_): fail('Z flag differs', pc_prev)
            if lv & 1 and bool(s6.mpu.p & 0x80) != bool(z.f & S_): fail('N flag differs', pc_prev)
            if lv & 4 and bool(s6.mpu.p & 1) != bool(z.f & C_):
                if skip_c:
                    if len(skipped_c) < 12: skipped_c.append('%04X(%s)' % (pc_prev, tz['engine'].get('%04X' % pc_prev, {}).get('op')))
                else: fail('C flag differs', pc_prev)

    cnt = 0
    hist = []
    skip_next = False
    last_main = 0
    mpu = s6.mpu
    while cnt < nmax:
        pc = mpu.pc
        hist.append(pc)
        if len(hist) > 200: del hist[:100]
        if pc == MAIN_LOOP and not env6.in_main:
            env6.in_main = env8.in_main = True
            print('reached MAIN_LOOP after', cnt, 'instructions, frame', env6.frames, flush=True)
        if pc == MAIN_LOOP and '--mods' in sys.argv and last_main % 40 == 39:
            # scenario: overwrite the level module (screen, color, params, hook code) on both sides, like the profiler did
            L = LEVELS[(last_main // 40) % 25]
            a0, dd = load_prg('TAXI_MOD_' + L)
            for sd in (s6, s8):
                for q, b in enumerate(dd):
                    sd.wr(a0 + q, b)
                sd.wr(0x71CF, 9)
            env6.level = env8.level = L
            s6.writes.clear(); z.writes.clear()
            last_main += 1
            print('-> module %s loaded over the running game (frame %d, instr %d)' % (L, env6.frames, cnt), flush=True)
            continue
        if pc == MAIN_LOOP:
            last_main += 1
            if last_main % 50 == 0:
                print('main loop iterations', last_main, 'instructions', cnt, flush=True)
        # ---- events
        if pc in EVENTS and pc in ev_sym:
            name = EVENTS[pc]
            run80(ev_sym[pc])                # Z80 arrives at the platform call
            if not name.startswith('k_') or True:
                handle_event(name, s6, env6)
                handle_event(name, s8, env8)
                if name == 'plat_wait_vblank' or name.startswith('k_') or True:
                    pass
            s6.do_return()
            s8.do_return()
            s6.writes.clear(); z.writes.clear()
            # event return: flags set by the platform are copied from the 6502 side (contract: platform returns 6502 flags)
            f = mpu.p
            z.f = (z.f & ~(Z_ | S_ | C_)) | (Z_ if f & 2 else 0) | (S_ if f & 0x80 else 0) | (C_ if f & 1 else 0)
            if (s6.A, s6.X, s6.Y) != (z.a, z.c, z.e): fail('registers differ after event ' + name, pc)
            cnt += 1
            continue
        if pc in HOOKS and pc in hook_sym:
            run80(hook_sym[pc])
            op = s8.rd(pc)
            if op == 0x60:                         # the level code switched this hook off (slot byte = RTS): the platform trampoline just returns
                z.pc = z.pop()
                mpu.step(); cnt += 1
                s6.writes.clear(); z.writes.clear()
                check(pc)
                continue
            tgt = op == 0x4C and (s8.rd(pc + 1) | s8.rd(pc + 2) << 8)
            if not tgt: fail('hook slot is neither JMP nor RTS (%02X)' % op, pc)
            z.pc = syms['im%s_%04X' % (env8.level, tgt)]
            mpu.step(); cnt += 1                  # the JMP slot
            s6.writes.clear(); z.writes.clear()
            continue
        if pc == 0x4741:                           # patched span 1: PLA..JSR $477A
            while mpu.pc != 0x477A:
                mpu.step(); cnt += 1
            run80(syms['il_477A'])
            check(pc, skip_regs=True)
            z.a, z.c, z.e = mpu.a, mpu.x, mpu.y        # TSX/PLA results are dead after the patch
            continue
        if pc == 0x5D3D:                           # drive check: replaced by "ZP $11 = $EA; rts" (the 6502 does the same here instead of running the check)
            s6.wr(0x11, 0xEA)
            s6.do_return()
            run80(lbl(mpu.pc))
            check(pc, skip_regs=True)
            z.a = mpu.a
            cnt += 1
            continue
        if pc == 0x5EB3:
            mpu.step(); cnt += 1
            run80(syms['il_5EB6'])
            s6.writes.clear(); z.writes.clear()
            continue
        if pc == 0x476D:                           # patched span 2: TXS/PHA/PHA/RTS back to the caller
            while 0x476D <= mpu.pc <= 0x477A:
                mpu.step(); cnt += 1
            run80(lbl(mpu.pc))
            check(pc, skip_regs=True)
            z.a, z.c, z.e = mpu.a, mpu.x, mpu.y
            continue
        # ---- normal instruction
        prev_op = tz['engine'].get('%04X' % pc, {}).get('op')
        cbef.clear(); cbef.extend([mpu.p & 1, z.f & C_])
        fl.append('%04X:%02X/%02X' % (pc, mpu.p, z.f))
        if len(fl) > 12: del fl[0]
        mpu.step()
        cnt += 1
        npc = mpu.pc
        try:
            tgt = lbl(npc)
        except KeyError:
            fail('no Z80 label for 6502 pc %04X' % npc, pc)
        run80(tgt)
        info = tz['engine'].get('%04X' % pc) or (live.get(env8.level, {}).get('%04X' % pc) if env8.level else None) or {}
        if info.get('op') == 'PLA' and info.get('pair'):
            z.a = mpu.a
        check(pc, skip_c=info.get('op') in ('SEC', 'CLC', 'CMP', 'CPX', 'CPY', 'SBC'))
        if cnt % 100000 == 0:
            print('ok', cnt, 'instructions, frame', env6.frames, 'level', env8.level, flush=True)
    print('joystick reads (pc value count):', ' '.join('%04X:%02X:x%d' % (k[0], k[1], n) for k, n in list(s6.joylog.items())[:40]))
    pcs = collections.Counter(hist)
    print('hot pcs (last window):', ' '.join('%04X:%d' % kv for kv in pcs.most_common(8)))
    print('PASS: %d instructions, %d main-loop iterations, no divergence (frames %d)' % (cnt, last_main, env6.frames))


main()
