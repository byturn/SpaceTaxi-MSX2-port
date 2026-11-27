"""6502 cycle profiler for Space Taxi (TAXI_CMD) using py65 with stubbed KERNAL/VIC/CIA.

Runs the real game from MAIN_ENTRY (tapping fire through the menus), then measures CPU cycles of
every MAIN_LOOP iteration (two halves, between the WAIT_VBLANK calls) keyed by game state.
VIC sprite-sprite ($D01E) and sprite-background ($D01F) collisions are computed from real pixel overlap
(sprite data x char screen), so crash / landing / passenger paths are exercised. A simple autopilot
(or random fuzz) drives the joystick.

Usage: python -I profile6502.py [loops] [seed] [fuzz]
"""
import os, sys, struct, collections, random
from py65.devices.mpu6502 import MPU
from py65.memory import ObservableMemory

PRG = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'disasm', 'prg')
WAIT_VBLANK = 0x404B
MAIN_LOOP = 0x5F40
SEG_CALL1 = 0x5F94   # JSR WAIT_VBLANK #1 in MAIN_LOOP
SEG_CALL2 = 0x5FA3   # JSR WAIT_VBLANK #2 in MAIN_LOOP
BYEBYE = 0x5FBB
FRAME = 19656        # PAL C64 cycles per frame (NTSC: 17030)

def prg(name):
    d = open(os.path.join(PRG, name + '.prg'), 'rb').read()
    return struct.unpack('<H', d[:2])[0], d[2:]

class Sim:
    def __init__(self, seed=1, mode='auto'):
        self.mem = ObservableMemory()
        self.mpu = MPU(memory=self.mem)
        self.keys = collections.deque()
        self.name = b''
        self.frames = 0
        self.seg = []
        self.loops = []       # (walk, frozen, passenger, cycles_total)
        self.last_vb = 0
        self.music_cycles = []
        self.tap = True       # before MAIN_LOOP: tap fire to pass menus
        self.in_main = False
        self.rng = random.Random(seed)
        self.mode = mode
        self.hits = collections.Counter()
        self.fire_until = 0
        self.fire_next = 0
        self.cur = None
        for n in ['TAXI_CMD', 'TAXI_MUSIC', 'TAXI_VOICE', 'TAXI_VOC', 'TAXI_CHAR', 'TAXI_SPRI']:
            a, d = prg(n)
            self.mem[a:a + len(d)] = list(d)
        m = self.mem
        m.subscribe_to_read(range(0xD019, 0xD01A), lambda a: 0x81)
        m.subscribe_to_read(range(0xD012, 0xD013), lambda a: self.frames & 0xFF)
        m.subscribe_to_read(range(0xD011, 0xD012), self.rd_d011)
        m.subscribe_to_read(range(0xDC00, 0xDC01), self.rd_joy)
        m.subscribe_to_read(range(0xDC01, 0xDC02), lambda a: 0xFF)
        m.subscribe_to_read(range(0xD01E, 0xD01F), lambda a: self.collide()[0])
        m.subscribe_to_read(range(0xD01F, 0xD020), lambda a: self.collide()[1])
        self.mem[0x0314] = 0x31; self.mem[0x0315] = 0xEA
        self.d011 = 0

    # ---------- VIC ----------
    def rd_d011(self, a):
        self.d011 ^= 0x80
        return self.d011

    def sprite_pixels(self, i):
        m = self.mem
        if not (m[0xD015] >> i) & 1:
            return set()
        X = m[0xD000 + 2 * i] | (((m[0xD010] >> i) & 1) << 8)
        Y = m[0xD001 + 2 * i]
        base = m[0x7F8 + i] * 64
        mc = (m[0xD01C] >> i) & 1
        px = set()
        for r in range(21):
            w = (m[base + r * 3] << 16) | (m[base + r * 3 + 1] << 8) | m[base + r * 3 + 2]
            if not w:
                continue
            if mc:
                for k in range(12):
                    if (w >> (22 - 2 * k)) & 3:
                        px.add((X - 24 + 2 * k, Y - 50 + r)); px.add((X - 24 + 2 * k + 1, Y - 50 + r))
            else:
                for k in range(24):
                    if (w >> (23 - k)) & 1:
                        px.add((X - 24 + k, Y - 50 + r))
        return px

    def bg_fg(self, x, y):
        if not (0 <= x < 320 and 0 <= y < 200):
            return 0
        m = self.mem
        d018 = m[0xD018]
        scr = ((d018 >> 4) & 15) * 0x400
        chb = ((d018 >> 1) & 7) * 0x800
        ch = m[scr + (y >> 3) * 40 + (x >> 3)]
        return (m[chb + ch * 8 + (y & 7)] >> (7 - (x & 7))) & 1

    def collide(self):
        sp = [self.sprite_pixels(i) for i in range(8)]
        spsp = spbg = 0
        for i in range(8):
            if not sp[i]:
                continue
            if any(self.bg_fg(x, y) for x, y in sp[i]):
                spbg |= 1 << i
            for j in range(i + 1, 8):
                if sp[j] and not sp[i].isdisjoint(sp[j]):
                    spsp |= (1 << i) | (1 << j)
        return spsp, spbg

    # ---------- input ----------
    def rd_joy(self, a):
        if self.tap:
            return 0xEF if (self.mpu.processorCycles // 30000) % 2 == 0 else 0xFF
        return 0xE0 | self.joy_bits()

    def joy_bits(self):
        """active-low: bit0 up,1 down,2 left,3 right,4 fire"""
        m = self.mem
        if self.mode == 'fuzz':
            pat = [0b11110, 0b10110, 0b11110, 0b10110, 0b11011, 0b11110, 0b11101, 0b11111, 0b01111, 0b11110]
            return pat[(self.frames // 40) % len(pat)]
        # autopilot: fly to the pad in OKLAND and land with gear down
        x = m[0x71A7] | ((m[0x718D] & 1) << 8); y = m[0x71A8]
        s16 = lambda v: v - 65536 if v > 32767 else v
        vy = s16((m[0x714F] << 8) | m[0x714E]); vx = s16((m[0x714D] << 8) | m[0x714C])
        p = m[0x7D8E]
        bits = 0x1F
        if 1 <= p <= 9:
            rec = 0x7D0A + (p - 1) * 8
            x1 = (m[rec] << 8) | m[rec + 1]; x2 = (m[rec + 2] << 8) | m[rec + 3]
            tx = (x1 + x2) // 2 + 24 - 6; ty = m[rec + 4] + 50 - 21
        else:
            tx, ty = 160 + 24, 100
        dx = tx - x; dy = ty - y
        aligned = abs(dx) <= 6
        if not aligned:
            bits &= ~(0x08 if dx > 0 else 0x04)
            if (dx > 0 and vx > 0x180) or (dx < 0 and vx < -0x180):
                bits |= 0x0C                      # cruise: coast
            if abs(dx) < 30 and abs(vx) > 0x80 and (vx > 0) == (dx > 0):
                bits = (bits | 0x0C) & ~(0x04 if vx > 0 else 0x08)   # brake
            want_up = (dy > -40 and vy >= -0x40) or y > ty - 40
        else:
            if vx > 0x40: bits &= ~0x04
            elif vx < -0x40: bits &= ~0x08
            want_up = vy > (0x60 if dy < 25 else 0x120)
        if want_up:
            bits &= ~0x01
        # gear: fire toggles on an edge; lower the gear when close above the pad, raise it when far
        want_gear = abs(dx) < 16 and -45 < dy < 12
        if self.frames >= self.fire_until and want_gear != bool(m[0x7197] & 1):
            self.fire_until = self.frames + 4; self.fire_next = self.frames + 14
        if self.frames < self.fire_until:
            bits &= ~0x10
        return bits

    # ---------- CPU glue ----------
    def rts(self):
        m, c = self.mem, self.mpu
        lo = m[0x100 + ((c.sp + 1) & 0xFF)]; hi = m[0x100 + ((c.sp + 2) & 0xFF)]
        c.sp = (c.sp + 2) & 0xFF
        c.pc = ((hi << 8) | lo) + 1

    def kernal(self, pc):
        c, m = self.mpu, self.mem
        if pc == 0xFFBD:   # SETNAM
            ptr = c.x | (c.y << 8)
            self.name = bytes(m[ptr + i] for i in range(c.a))
        elif pc == 0xFFD5:  # LOAD
            nm = self.name.decode('latin1').upper().split(':')[-1].replace('/', '_')
            try:
                a, d = prg(nm)
            except Exception:
                c.p |= 1; self.rts(); return
            m[a:a + len(d)] = list(d)
            c.x = (a + len(d)) & 0xFF; c.y = (a + len(d)) >> 8; c.p &= ~1
        elif pc == 0xFFE4:  # GETIN
            ra = m[0x100 + ((c.sp + 1) & 0xFF)] | (m[0x100 + ((c.sp + 2) & 0xFF)] << 8)
            if ra + 1 == 0x5DFA:      # disk error-channel read: pretend the drive answered CR
                c.a = 0x0D
            else:
                c.a = self.keys.popleft() if self.keys else 0
            c.p = (c.p & ~0x82) | (0x02 if c.a == 0 else 0) | (0x80 if c.a & 0x80 else 0)
        elif pc == 0xFFE1:  # STOP
            c.a = 0xFF; c.p &= ~2
        elif pc == 0xFFD8:  # SAVE
            c.p &= ~1
        self.rts()

    def run_music(self):
        """Run the IRQ handler installed at $0314 once and count its cycles."""
        c, m = self.mpu, self.mem
        tgt = m[0x0314] | (m[0x0315] << 8)
        if tgt in (0xEA31, 0):
            return
        saved = (c.pc, c.a, c.x, c.y, c.sp, c.p)
        for v in (0xFF, 0xFD):
            m[0x100 + c.sp] = v; c.sp = (c.sp - 1) & 0xFF
        c.pc = tgt
        c0 = c.processorCycles
        for _ in range(200000):
            if c.pc >= 0xE000 or c.pc == 0xFFFE:
                break
            c.step()
        self.music_cycles.append(c.processorCycles - c0)
        c.pc, c.a, c.x, c.y, c.sp, c.p = saved

    def run(self, want_loops=400, max_steps=200_000_000):
        c, m = self.mpu, self.mem
        if not getattr(self, 'started', False):
            c.pc = 0x4000; self.next_irq = FRAME; self.started = True
        steps = 0
        HOOK = {0x43F3: 'CRASH_PENALTY', 0x43A5: 'TIP_RESET', 0x6C7F: 'SPEAK', 0x6B4C: 'CRASH_DONE', 0x6A01: 'COLL_HANDLE'}
        while steps < max_steps:
            pc = c.pc
            if c.processorCycles >= self.next_irq:
                self.next_irq += FRAME
                self.run_music()
                pc = c.pc
            if pc in (0x4101, 0x44CF, 0x9802):            # busy delay / wait-for-song-end / blocking speech: skip
                if pc == 0x9802: self.hits['SPEAK_CALL'] += 1
                self.rts(); steps += 1; continue
            if 0xFF81 <= pc <= 0xFFF0 and pc != 0xFFFE:
                self.kernal(pc); steps += 1; continue
            if pc in HOOK:
                self.hits[HOOK[pc]] += 1
            if pc == WAIT_VBLANK:
                ra = m[0x100 + ((c.sp + 1) & 0xFF)] | (m[0x100 + ((c.sp + 2) & 0xFF)] << 8)
                site = ra - 2
                now = c.processorCycles
                if site == SEG_CALL1:
                    self.cur = now - self.last_vb
                    self.state = (m[0x7163], m[0x7164], m[0x71CD])
                elif site == SEG_CALL2 and self.cur is not None:
                    self.loops.append(self.state + (self.cur + now - self.last_vb,))
                    self.cur = None
                    if len(self.loops) >= want_loops:
                        return
                if c.processorCycles < self.next_irq:
                    c.processorCycles = self.next_irq
                self.next_irq = c.processorCycles + FRAME
                self.frames += 1
                self.rts()
                self.run_music()
                self.last_vb = c.processorCycles
                continue
            if pc == MAIN_LOOP and not self.in_main:
                self.in_main = True; self.tap = False
                print('reached MAIN_LOOP after', steps, 'steps, frame', self.frames, flush=True)
            if pc == BYEBYE and self.in_main:
                print('BYEBYE (game over) after', len(self.loops), 'loops'); return
            if steps % 5_000_000 == 0 and steps:
                print('steps', steps, 'pc', hex(pc), 'loops', len(self.loops), flush=True)
            c.step(); steps += 1

def pct(v, q):
    v = sorted(v); return v[min(len(v) - 1, int(len(v) * q))]

def report(s):
    print('--- MAIN_LOOP work per iteration (6502 cycles, both halves; budget %d per 2 frames) ---' % (2 * FRAME))
    tot = [l[3] for l in s.loops]
    if tot:
        print('all: n', len(tot), 'median', pct(tot, .5), 'p95', pct(tot, .95), 'p99', pct(tot, .99), 'max', max(tot))
    by = collections.defaultdict(list)
    for walk, frz, pas, cyc in s.loops:
        by[(walk, frz)].append(cyc)
    print('by (WALK, TAXI_FROZEN):')
    for k in sorted(by):
        v = by[k]
        print(f'  WALK={k[0]} FROZEN={k[1]}: n={len(v):4d} median={pct(v,.5):6d} max={max(v):6d}')
    print('events:', dict(s.hits))
    mc = s.music_cycles
    if mc:
        print('music irq cycles: median', pct(mc, .5), 'max', max(mc))

if __name__ == '__main__':
    args = sys.argv[1:]
    mode = 'fuzz' if 'fuzz' in args else 'auto'
    nums = [int(a) for a in args if a.isdigit()]
    s = Sim(nums[1] if len(nums) > 1 else 1, mode)
    s.run(nums[0] if nums else 400)
    report(s)
