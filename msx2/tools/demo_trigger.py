"""Original: idle on the title screen (no fire): log the KERNAL file names the engine asks for and the frame number -> when does the demo start?"""
import sys, os, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import profile6502 as P
s = P.Sim(1, 'idle')
s.tap = False
s.joy_bits = lambda: 0x1F
orig = s.kernal
def kernal(pc):
    if pc == 0xFFBD:
        c, m = s.mpu, s.mem
        ptr = c.x | (c.y << 8)
        nm=bytes(m[ptr + i] for i in range(c.a))
        st=[(m[0x100+((c.sp+1+k)&0xFF)] | (m[0x100+((c.sp+2+k)&0xFF)]<<8))+1 for k in (0,2,4,6)]
        print('frame %d: SETNAM %r ret %s' % (s.frames, nm, [hex(x) for x in st]), flush=True)
    orig(pc)
s.kernal = kernal
t0 = time.time()
limit = int(sys.argv[1]) if len(sys.argv) > 1 else 20000
last = 0
while s.frames < limit and time.time() - t0 < 560:
    s.run(10**9, max_steps=500000)
    if s.frames // 1000 != last:
        last = s.frames // 1000
        print('frames', s.frames, 'pc', hex(s.mpu.pc), flush=True)
print('done frames', s.frames)
