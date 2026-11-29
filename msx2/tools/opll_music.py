"""BGM for the OPLL (YM2413): the songs rendered by render_music.py are SID register logs (tick = 20 ms).  Here the three SID voices are followed (waveform, gate,
frequency, the ADSR envelope at the 50 Hz tick) and turned into OPLL register writes: records (dt, register, value) as in the PSG songs.  Instruments come from
art/opll_instruments.txt.  Usage: python -I opll_music.py [song]  (prints statistics)"""
import os, sys, math, pickle
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '..')
ATK = [2, 8, 16, 24, 38, 56, 68, 80, 100, 250, 500, 800, 1000, 3000, 5000, 8000]            # SID attack times (ms)
DEC = [6, 24, 48, 72, 114, 168, 204, 240, 300, 750, 1500, 2400, 3000, 9000, 15000, 24000]    # decay / release times (ms)
TICK_MS = 20.0
SID_PAL = 985248.0

def load_cfg():
    waves, over = {}, {}
    for ln in open(os.path.join(ROOT, 'art', 'opll_instruments.txt'), encoding='utf-8'):
        ln = ln.split('#')[0].split()
        if not ln: continue
        if ln[0] == 'song':
            over[(int(ln[1]), int(ln[3]))] = tuple(int(x) for x in ln[4:8])
        else:
            waves[int(ln[0])] = tuple(int(x) for x in ln[1:5])
    return waves, over

def fnum(hz):
    """OPLL: hz = F * 49716 / 2^(19 - block); the lowest block that keeps F <= 511"""
    for blk in range(8):
        f = hz * 2 ** (19 - blk) / 49716.0
        if f < 512: return blk, max(1, int(round(f)))
    return 7, 511

def convert(song, ticks, log, cfg):
    waves, over = cfg
    regs = [0] * 32
    byt = {}
    for t, r, v in log: byt.setdefault(t, []).append((r, v))
    vs = [dict(lvl=0.0, st=0, gate=0, pend=False, keyed=False, f=None, blk=None, vol=None, inst=None) for _ in range(3)]
    out, last = [], 0
    def emit(t, r, v):
        nonlocal last
        out.append((t - last, r, v)); last = t
    for t in range(ticks + 1):
        for r, v in byt.get(t, []): regs[r] = v
        master = (regs[24] & 15) / 15.0
        for k in range(3):
            b, s = 7 * k, vs[k]
            ctrl = regs[b + 4]
            g = ctrl & 1
            if g and not s['gate']: s['st'] = 1; s['pend'] = True          # attack (a new note)
            if not g and s['gate']: s['st'] = 4                              # release
            s['gate'] = g
            ad, sr = regs[b + 5], regs[b + 6]
            sus = (sr >> 4) / 15.0
            if s['st'] == 1:
                s['lvl'] = min(1.0, s['lvl'] + TICK_MS / ATK[ad >> 4])
                if s['lvl'] >= 1.0: s['st'] = 2
            elif s['st'] == 2:
                s['lvl'] = max(sus, s['lvl'] - TICK_MS / DEC[ad & 15])
                if s['lvl'] <= sus: s['st'] = 3
            elif s['st'] == 3: s['lvl'] = sus
            elif s['st'] == 4:
                s['lvl'] = max(0.0, s['lvl'] - TICK_MS / DEC[sr & 15])
                if s['lvl'] <= 0.0: s['st'] = 0
            a = s['lvl'] * master
            freq = regs[b] | regs[b + 1] << 8
            hz = freq * SID_PAL / 16777216.0
            wave = ctrl >> 4
            if wave & 8 or not (wave & 7) or hz < 20: a = 0.0 if not s['keyed'] else a      # noise / no waveform: no OPLL note
            if wave & 8 or not (wave & 7): a = 0.0
            ch = k
            blk, fn = fnum(hz) if hz >= 20 else (0, 1)
            # instrument
            ins, bass, below, att = over.get((song, k), waves.get(wave & 7) or waves.get(1))
            inst = bass if hz < below else ins
            vol = 15 if a <= 0.004 else min(15, int(round(-20 * math.log10(a) / 3.0))) 
            vol = min(15, vol + att) if a > 0.004 else 15
            on = a > 0.004
            if on and s['pend']:
                if s['keyed']: emit(t, 0x20 + ch, (s['blk'] << 1) | (s['f'] >> 8))                  # retrigger: key off first
                emit(t, 0x10 + ch, fn & 255)
                emit(t, 0x30 + ch, (inst << 4) | vol)
                emit(t, 0x20 + ch, 0x10 | (blk << 1) | (fn >> 8))
                s.update(keyed=True, f=fn, blk=blk, vol=vol, inst=inst, pend=False)
            elif s['keyed']:
                if not on:
                    emit(t, 0x20 + ch, (s['blk'] << 1) | (s['f'] >> 8)); s['keyed'] = False
                else:
                    if fn != s['f'] or blk != s['blk']:
                        emit(t, 0x10 + ch, fn & 255); emit(t, 0x20 + ch, 0x10 | (blk << 1) | (fn >> 8)); s['f'], s['blk'] = fn, blk
                    if vol != s['vol'] or inst != s['inst']:
                        emit(t, 0x30 + ch, (inst << 4) | vol); s['vol'], s['inst'] = vol, inst
            elif s['pend'] and not on and not s['gate']: s['pend'] = False
    for k in range(3):
        if vs[k]['keyed']: emit(ticks, 0x20 + k, (vs[k]['blk'] << 1) | (vs[k]['f'] >> 8))
    return out

def songs_opll():
    songs = pickle.load(open(os.path.join(ROOT, 'build', 'music_songs.pkl'), 'rb'))
    cfg = load_cfg()
    res = []
    for n in range(8):
        ticks, log, loop = songs[n]
        res.append((ticks, convert(n, ticks, log, cfg)))
    return res

if __name__ == '__main__':
    tot = 0
    for n, (ticks, recs) in enumerate(songs_opll()):
        print('song %d: %4d ticks, %4d OPLL writes (%d bytes)' % (n, ticks, len(recs), 3 * len(recs)))
        tot += 3 * len(recs)
    print('total', tot, 'bytes')
