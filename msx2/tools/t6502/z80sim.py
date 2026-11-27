"""Minimal Z80 interpreter: exactly the instruction forms the Space Taxi translator emits (plus a few neighbours).
Flags S Z C are exact; H, PV, N are approximated (the translated code never branches on them).
Writes are recorded in self.writes (list of (address, value)) for the differential test."""
S_, Z_, H_, PV_, N_, C_ = 0x80, 0x40, 0x10, 0x04, 0x02, 0x01


class Z80:
    def __init__(self, mem):
        self.m = mem
        self.a = self.f = self.b = self.c = self.d = self.e = self.h = self.l = 0
        self.ixh = self.ixl = self.iyh = self.iyl = 0
        self.forced_ix = False
        self.sp = 0xFF00
        self.pc = 0
        self.a2 = self.f2 = 0
        self.writes = []
        self.rec = True
        self.ixa = None

    # -- memory
    def rb(self, a):
        return self.m[a & 0xFFFF]

    def wb(self, a, v):
        a &= 0xFFFF
        self.m[a] = v & 0xFF
        if self.rec:
            self.writes.append((a, v & 0xFF))

    def rw(self, a):
        return self.rb(a) | self.rb(a + 1) << 8

    def ww(self, a, v):
        self.wb(a, v & 0xFF)
        self.wb(a + 1, v >> 8)

    def push(self, v):
        self.sp = (self.sp - 2) & 0xFFFF
        self.ww(self.sp, v)

    def pop(self):
        v = self.rw(self.sp)
        self.sp = (self.sp + 2) & 0xFFFF
        return v

    @property
    def hl(self): return self.h << 8 | self.l

    @hl.setter
    def hl(self, v): self.h, self.l = (v >> 8) & 0xFF, v & 0xFF

    @property
    def ix(self): return self.ixh << 8 | self.ixl

    @ix.setter
    def ix(self, v): self.ixh, self.ixl = (v >> 8) & 0xFF, v & 0xFF

    @property
    def bc(self): return self.b << 8 | self.c

    @property
    def de(self): return self.d << 8 | self.e

    def fetch(self):
        v = self.m[self.pc]
        self.pc = (self.pc + 1) & 0xFFFF
        return v

    def fetch16(self):
        lo = self.fetch()
        return lo | self.fetch() << 8

    # -- register access by 3-bit code (6 = (hl))
    def getr(self, r, ix=False):
        if r == 0: return self.b
        if r == 1: return self.c
        if r == 2: return self.d
        if r == 3: return self.e
        if r == 4: return self.ixh if ix else self.h
        if r == 5: return self.ixl if ix else self.l
        if r == 6: return self.rb(self.hl if self.ixa is None else self.ixa)
        return self.a

    def setr(self, r, v, ix=False):
        v &= 0xFF
        if r == 0: self.b = v
        elif r == 1: self.c = v
        elif r == 2: self.d = v
        elif r == 3: self.e = v
        elif r == 4:
            if ix: self.ixh = v
            else: self.h = v
        elif r == 5:
            if ix: self.ixl = v
            else: self.l = v
        elif r == 6: self.wb(self.hl if self.ixa is None else self.ixa, v)
        else: self.a = v

    def getrp(self, p, ixp=False):
        return (self.bc, self.de, self.ix if ixp else self.hl, self.sp)[p]

    def setrp(self, p, v, ixp=False):
        v &= 0xFFFF
        if p == 0: self.b, self.c = v >> 8, v & 0xFF
        elif p == 1: self.d, self.e = v >> 8, v & 0xFF
        elif p == 2:
            if ixp: self.ix = v
            else: self.hl = v
        else: self.sp = v

    # -- flag helpers
    def szf(self, v, extra=0):
        return (S_ if v & 0x80 else 0) | (Z_ if (v & 0xFF) == 0 else 0) | extra

    def alu(self, k, v):
        a = self.a
        c = self.f & C_
        if k in (0, 1):                      # add / adc
            cin = c if k == 1 else 0
            r = a + v + cin
            self.f = self.szf(r, (C_ if r > 255 else 0) | (H_ if (a & 15) + (v & 15) + cin > 15 else 0))
            self.a = r & 0xFF
        elif k in (2, 3, 7):                 # sub / sbc / cp
            cin = c if k == 3 else 0
            r = a - v - cin
            self.f = self.szf(r, N_ | (C_ if r < 0 else 0) | (H_ if (a & 15) - (v & 15) - cin < 0 else 0))
            if k != 7: self.a = r & 0xFF
        elif k == 4:
            self.a = a & v
            self.f = self.szf(self.a, H_)
        elif k == 5:
            self.a = a ^ v
            self.f = self.szf(self.a)
        else:
            self.a = a | v
            self.f = self.szf(self.a)

    def cond(self, cc):
        f = self.f
        return [not f & Z_, bool(f & Z_), not f & C_, bool(f & C_), not f & PV_, bool(f & PV_), not f & S_, bool(f & S_)][cc]

    def step(self):
        if self.m[self.pc] == 0xFD:              # IY instructions run as IX ones with the register pairs swapped
            self.pc = (self.pc + 1) & 0xFFFF
            self.ixh, self.iyh = self.iyh, self.ixh
            self.ixl, self.iyl = self.iyl, self.ixl
            self.forced_ix = True
            try:
                self._step()
            finally:
                self.ixh, self.iyh = self.iyh, self.ixh
                self.ixl, self.iyl = self.iyl, self.ixl
                self.forced_ix = False
        else:
            self._step()

    def _step(self):
        op = self.fetch()
        ix = False
        self.ixa = None                          # address of the (ix+d) operand if the instruction has one
        if self.forced_ix:                       # FD prefix: IY and IX were swapped by step(), the opcode is the real one
            ix = True
            self.forced_ix = False
        elif op == 0xDD:
            ix = True
            op = self.fetch()
        if ix and op == 0xCB:
            d = self.fetch()
            d = d - 256 if d > 127 else d
            op2 = self.fetch()
            self.ixa = (self.ix + d) & 0xFFFF
            self.cb_op(op2, self.ixa)
            return
        x, y, z = op >> 6, (op >> 3) & 7, op & 7
        p, q = y >> 1, y & 1
        if ix and ((x == 1 and (y == 6 or z == 6) and op != 0x76) or (x == 2 and z == 6) or (x == 0 and z in (4, 5, 6) and y == 6)):
            d = self.fetch()
            d = d - 256 if d > 127 else d
            self.ixa = (self.ix + d) & 0xFFFF
        if x == 1:
            if op == 0x76: raise RuntimeError('halt')
            rix = ix and self.ixa is None          # (ix+d) forms use the real H / L as the other operand
            self.setr(y, self.getr(z, rix), rix)
        elif x == 2:
            self.alu(y, self.getr(z, ix and self.ixa is None))
        elif x == 0:
            if z == 0:
                if y == 0: pass
                elif y == 1:
                    self.a, self.a2 = self.a2, self.a
                    self.f, self.f2 = self.f2, self.f
                elif y == 2:                         # DJNZ
                    d = self.fetch()
                    d = d - 256 if d > 127 else d
                    self.b = (self.b - 1) & 0xFF
                    if self.b: self.pc = (self.pc + d) & 0xFFFF
                elif y in (3, 4, 5, 6, 7):
                    d = self.fetch()
                    d = d - 256 if d > 127 else d
                    if y == 3 or self.cond(y - 4):
                        self.pc = (self.pc + d) & 0xFFFF
                else: raise RuntimeError('op %02X' % op)
            elif z == 1:
                if q == 0: self.setrp(p, self.fetch16(), ix)
                else:
                    r = (self.ix if ix else self.hl) + self.getrp(p, ix)
                    self.f = (self.f & ~(C_ | N_)) | (C_ if r > 0xFFFF else 0)
                    if ix: self.ix = r
                    else: self.hl = r
            elif z == 2:
                if p == 0:
                    if q: self.a = self.rb(self.bc)
                    else: self.wb(self.bc, self.a)
                elif p == 1:
                    if q: self.a = self.rb(self.de)
                    else: self.wb(self.de, self.a)
                elif p == 2:
                    nn = self.fetch16()
                    if q: self.hl = self.rw(nn)
                    else: self.ww(nn, self.hl)
                else:
                    nn = self.fetch16()
                    if q: self.a = self.rb(nn)
                    else: self.wb(nn, self.a)
            elif z == 3:
                self.setrp(p, self.getrp(p, ix) + (1 if q == 0 else -1), ix)
            elif z in (4, 5):
                v = self.getr(y, ix)
                r = v + (1 if z == 4 else -1)
                self.setr(y, r, ix)
                self.f = (self.f & C_) | self.szf(r) | (N_ if z == 5 else 0)
            elif z == 6:
                self.setr(y, self.fetch(), ix)
            else:
                if y == 6: self.f |= C_
                elif y == 7: self.f ^= C_
                elif y == 5: self.a ^= 0xFF; self.f |= H_ | N_        # CPL
                else:                                # RLCA RRCA RLA RRA (only carry changes)
                    a, c = self.a, self.f & C_
                    if y == 0: self.a = (a << 1 | a >> 7) & 0xFF; nc = a >> 7
                    elif y == 1: self.a = (a >> 1 | (a & 1) << 7) & 0xFF; nc = a & 1
                    elif y == 2: self.a = (a << 1 | c) & 0xFF; nc = a >> 7
                    elif y == 3: self.a = (a >> 1 | c << 7) & 0xFF; nc = a & 1
                    else: raise RuntimeError('op %02X' % op)
                    self.f = (self.f & ~(C_ | N_ | H_)) | nc
        else:                                  # x == 3
            if z == 0:
                if self.cond(y): self.pc = self.pop()
            elif z == 1:
                if q == 0:
                    v = self.pop()
                    if p == 0: self.setrp(0, v)
                    elif p == 1: self.setrp(1, v)
                    elif p == 2:
                        if ix: self.ix = v
                        else: self.hl = v
                    else: self.a, self.f = v >> 8, v & 0xFF
                elif p == 0: self.pc = self.pop()
                elif p == 2: self.pc = self.hl
                else: raise RuntimeError('op %02X' % op)
            elif z == 2:
                nn = self.fetch16()
                if self.cond(y): self.pc = nn
            elif z == 3:
                if y == 0: self.pc = self.fetch16()
                elif y == 1: self.cb()
                elif y == 5:                         # EX DE,HL
                    self.d, self.h = self.h, self.d
                    self.e, self.l = self.l, self.e
                else: raise RuntimeError('op %02X at %04X' % (op, self.pc - 1))
            elif z == 4:
                nn = self.fetch16()
                if self.cond(y):
                    self.push(self.pc)
                    self.pc = nn
            elif z == 5:
                if q == 0:
                    v = (self.bc, self.de, self.ix if ix else self.hl, self.a << 8 | self.f)[p]
                    self.push(v)
                elif p == 0:
                    nn = self.fetch16()
                    self.push(self.pc)
                    self.pc = nn
                elif p == 2:
                    self.ed()
                else: raise RuntimeError('op %02X' % op)
            elif z == 6:
                self.alu(y, self.fetch())
            else: raise RuntimeError('op %02X' % op)

    def ed(self):
        op = self.fetch()
        if op == 0xB0:                           # LDIR
            while True:
                self.wb(self.de, self.rb(self.hl))
                self.hl = self.hl + 1
                v = (self.de + 1) & 0xFFFF
                self.d, self.e = v >> 8, v & 0xFF
                n = (self.bc - 1) & 0xFFFF
                self.b, self.c = n >> 8, n & 0xFF
                if n == 0: break
            self.f &= ~(PV_ | N_ | H_)
        elif op == 0x44:                         # NEG
            v = self.a
            r = -v
            self.f = self.szf(r, N_ | (C_ if v else 0))
            self.a = r & 0xFF
        elif op in (0x42, 0x52, 0x62, 0x72):         # SBC HL,rr
            v = self.getrp((op >> 4) & 3) if op != 0x62 else self.hl
            r = self.hl - v - (self.f & C_)
            self.f = (S_ if r & 0x8000 else 0) | (Z_ if (r & 0xFFFF) == 0 else 0) | N_ | (C_ if r < 0 else 0)
            self.hl = r
        elif op in (0x4A, 0x5A, 0x6A, 0x7A):         # ADC HL,rr
            v = self.getrp((op >> 4) & 3)
            r = self.hl + v + (self.f & C_)
            self.f = (S_ if r & 0x8000 else 0) | (Z_ if (r & 0xFFFF) == 0 else 0) | (C_ if r > 0xFFFF else 0)
            self.hl = r
        elif op in (0x43, 0x53, 0x63, 0x73):         # LD (nn),rr
            self.ww(self.fetch16(), self.getrp((op >> 4) & 3))
        elif op in (0x4B, 0x5B, 0x6B, 0x7B):         # LD rr,(nn)
            self.setrp((op >> 4) & 3, self.rw(self.fetch16()))
        else: raise RuntimeError('ed %02X' % op)

    def cb(self):
        self.cb_op(self.fetch(), None)

    def cb_op(self, op, addr):
        x, y, z = op >> 6, (op >> 3) & 7, op & 7
        v = self.rb(addr) if addr is not None else self.getr(z)
        if x == 0:
            c = self.f & C_
            if y == 0: r = (v << 1 | v >> 7) & 0xFF; nc = v >> 7
            elif y == 1: r = (v >> 1 | (v & 1) << 7) & 0xFF; nc = v & 1
            elif y == 2: r = (v << 1 | c) & 0xFF; nc = v >> 7
            elif y == 3: r = (v >> 1 | c << 7) & 0xFF; nc = v & 1
            elif y == 4: r = (v << 1) & 0xFF; nc = v >> 7
            elif y == 5: r = (v >> 1 | v & 0x80) & 0xFF; nc = v & 1
            elif y == 7: r = v >> 1; nc = v & 1
            else: raise RuntimeError('cb %02X' % op)
            if addr is not None: self.wb(addr, r)
            else: self.setr(z, r)
            self.f = self.szf(r, nc)
        elif x == 1:                             # BIT y,r
            self.f = (self.f & C_) | H_ | (0 if (v >> y) & 1 else (Z_ | PV_)) | (S_ if y == 7 and v & 0x80 else 0)
        elif x == 2 or x == 3:                   # RES / SET
            r = (v & ~(1 << y)) if x == 2 else (v | (1 << y))
            if addr is not None: self.wb(addr, r)
            else: self.setr(z, r)
        else:
            raise RuntimeError('cb %02X' % op)
