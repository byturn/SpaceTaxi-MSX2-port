"""Test helper: python -I force_level.py N  -> load_level always loads level N (0..24);  python -I force_level.py off -> remove it."""
import re, sys, os
p = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'src', 'plat2.asm')
s = open(p, newline='').read()
s = re.sub(r"        ld a,\d+                 ; FORCE LEVEL\r?\n", "", s)
if sys.argv[1] != 'off':
    nl = '\r\n' if '\r\n' in s else '\n'
    a = "load_level:" + nl + "        cp 25" + nl + "        ret nc" + nl
    assert a in s
    s = s.replace(a, a + "        ld a,%d                 ; FORCE LEVEL%s" % (int(sys.argv[1]), nl))
open(p, 'w', newline='').write(s)
