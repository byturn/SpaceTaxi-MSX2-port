"""Render the 8 songs of the original SID music driver (TAXI_MUSIC at $C000, IRQ routine installed at $CF52) to per tick SID register logs with py65.
For every song: the list of (tick, reg, value) register changes until the song ends (or until its state repeats = loop point).
Usage: python -I render_music.py   (prints a summary and writes build/music_songs.pkl)"""
import os, sys, pickle
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import profile6502 as P

TRAP = 0xFFF0
MAXTICKS = 60 * 50                     # 60 seconds at the C64 jiffy rate (50 Hz)


class R(P.Sim):
    pass


def call(s, addr, a=None, x=None, y=None, limit=400000):
    c, m = s.mpu, s.mem
    m[0x100 + c.sp] = (TRAP - 1) >> 8; c.sp = (c.sp - 1) & 0xFF
    m[0x100 + c.sp] = (TRAP - 1) & 0xFF; c.sp = (c.sp - 1) & 0xFF
    if a is not None: c.a = a
    if x is not None: c.x = x
    if y is not None: c.y = y
    c.pc = addr
    n = 0
    while c.pc != TRAP and n < limit:
        c.step(); n += 1
    assert c.pc == TRAP, 'runaway at %04X' % c.pc


def call_irq(s, addr, limit=400000):
    c = s.mpu
    c.pc = addr
    n = 0
    while c.pc < 0xE000 and n < limit:        # the routine ends with a JMP to the KERNAL IRQ ($EA31)
        c.step(); n += 1
    assert c.pc >= 0xE000, 'irq runaway at %04X' % c.pc


def render(n):
    s = R(1, 'idle')
    m = s.mem
    m[0xA2] = 0
    m[0x0314] = 0x31; m[0x0315] = 0xEA
    for r in range(0xD400, 0xD420): m[r] = 0
    call(s, 0xCC00)                     # MUSIC_INIT
    call(s, 0xCB02, a=n)                # MUSIC_PLAY (A = song)
    vec = m[0x0314] | m[0x0315] << 8
    prev = [0] * 25
    log = []
    seen = {}
    loop = None
    ticks = 0
    for t in range(MAXTICKS):
        # the IRQ vector routine (music tick), then the KERNAL part: jiffy clock
        saved = m[0x0314], m[0x0315]
        call_irq(s, vec)
        m[0xA2] = (m[0xA2] + 1) & 0xFF
        cur = [m[0xD400 + i] for i in range(25)]
        for i in range(25):
            if cur[i] != prev[i]: log.append((t, i, cur[i]))
        prev = cur
        ticks = t + 1
        st = list(m[0xCB80:0xCBFF])
        for o in (4, 0x0B, 0x12):                   # per voice absolute wake up times -> relative to the jiffy clock
            st[o] = (st[o] - m[0xA2]) & 0xFF
        done = (m[0xCB81] | m[0xCB88]) == 0
        if done:
            break
        key = bytes(st) + bytes(m[0xD404:0xD405] + m[0xD40B:0xD40C] + m[0xD412:0xD413])
        if key in seen:
            loop = seen[key]
            break
        seen[key] = t
    return ticks, log, loop


if __name__ == '__main__':
    out = {}
    for n in range(8):
        ticks, log, loop = render(n)
        out[n] = (ticks, log, loop)
        print('song %d: %d ticks (%.1f s at 50 Hz), %d register changes, loop to tick %s' % (n, ticks, ticks / 50, len(log), loop))
    pickle.dump(out, open(os.path.join(HERE, '..', 'build', 'music_songs.pkl'), 'wb'))
