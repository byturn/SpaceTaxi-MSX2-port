"""Speech preview: the C64 speech streams (TAXI_VOC, run lengths of a 1 bit pulse train, 27 us units) rendered to WAV files for listening:
  <word>_raw.wav        the pulse train as it is (what the PSG toggling plays now)
  <word>_lp<f>.wav      low pass filtered (cut off f Hz)
  <word>_psg2ch_<f>.wav the filtered signal decimated to 8 kHz and quantised to the 123 levels two PSG channels can make (log volume steps, A + B summed)
Usage: python -I voice_preview.py [word codes in hex ...]   -> out/voice/"""
import os, sys, wave
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), 't6502'))
from c64img import load_prg
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'out', 'voice')
UNIT = 27e-6
FS = round(1 / UNIT)                    # one sample per unit: 37037 Hz
UNITS_FRAME = 728

def streams():
    a, d = load_prg('TAXI_VOC')
    tab, i = [], 0
    while d[i] != 0:
        tab.append((d[i], d[i + 1] | d[i + 2] << 8)); i += 3
    res = {}
    for wid, addr in tab:
        if addr < a or addr >= a + len(d): continue
        p = addr - a; q = p
        while d[q] != 0xFF: q += 1
        res[wid] = d[p:q]
    return res

def render(s):
    """edges -> +-1 square wave, one sample per 27 us unit; a sync marker pads the frame to 728 units"""
    out, lvl, cur = [], 1.0, 0
    for x in s:
        if x == 0xFE:
            n = max(0, UNITS_FRAME - cur); out += [lvl] * n; cur = 0
        else:
            lvl = -lvl; n = x + 2; out += [lvl] * n; cur += n
    return np.array(out)

def lowpass(x, fc, taps=201):
    n = np.arange(taps) - taps // 2
    h = np.sinc(2 * fc / FS * n) * np.hamming(taps)
    h /= h.sum()
    return np.convolve(x, h, mode='same')

def psg_levels():
    amp = [0.0] + [2 ** ((n - 15) / 2) for n in range(1, 16)]
    lv = {}
    for a in range(16):
        for b in range(16):
            v = round((amp[a] + amp[b]) / 2, 7)
            lv.setdefault(v, (a, b))
    k = sorted(lv)
    return np.array(k), [lv[v] for v in k]

def save(name, x, fs=FS):
    x = x / max(1e-9, np.abs(x).max()) * 0.8
    y = np.interp(np.arange(0, len(x) / fs, 1 / 44100), np.arange(len(x)) / fs, x)
    w = wave.open(os.path.join(OUT, name), 'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(44100)
    w.writeframes((y * 32767).astype('<i2').tobytes()); w.close()

PHRASES = {'hey_taxi': ['H', 'T'], 'pad3_please': ['P', '3', '!'], 'up_please': ['U', '!']}      # (guesses of the in game phrases: the letters are the word codes)

def phrase(words, names, gap=0.12):
    xs = []
    for k, ch in enumerate(names):
        xs.append(render(words[ord(ch)]))
        if k < len(names) - 1: xs.append(np.full(int(gap * FS), xs[-1][-1]))
    return np.concatenate(xs)

def main():
    os.makedirs(OUT, exist_ok=True)
    words = streams()
    args = sys.argv[1:] or ['50', '21', '36']
    lv, pairs = psg_levels()
    for arg in args:
        if arg in PHRASES: wid, x = arg, phrase(words, PHRASES[arg])
        else: wid = '%02X' % int(arg, 16); x = render(words[int(arg, 16)])
        save('%s_raw.wav' % wid, x)
        for fc in (1500, 2500, 3500):
            y = lowpass(x, fc)
            save('%s_lp%d.wav' % (wid, fc), y)
        y = lowpass(x, 2500)
        dec = y[::round(FS / 8000)]                    # ~8 kHz
        t = 0.5 + 0.5 * dec / max(1e-9, np.abs(dec).max())   # 0..1 amplitude (DC offset 0.5)
        q = lv[np.abs(lv[None, :] - t[:, None]).argmin(axis=1)]
        save('%s_psg2ch_2500.wav' % wid, q - q.mean(), fs=FS / round(FS / 8000))
        print('%s: %.2f s, levels used %d' % (wid, len(x) / FS, len(set(q.round(5)))))
    print('written to', os.path.abspath(OUT))
main()
