#!/usr/bin/env bash
# syncprof.sh "H 3 32" "F 3 8" ... : per sync phase times (ms) of levels (letter row mask), addresses taken from the current build/plat2.sym
cd "$(dirname "$0")/.."
export OPENMSX_USER_DATA="D:/MSX/__work/_a2sabotage/msx2/build/ud"
python -I - <<'PY'
import re
sym=open('build/plat2.sym').read()
a=lambda n: re.search(r'^%s: EQU 0x0000([0-9A-F]+)'%re.escape(n),sym,re.M).group(1)
s=open('tools/syncprof.tcl',encoding='utf-8').read()
s=re.sub(r'after time 40 \{ b .* \}\n','after time 40 { b 0x%s S; b 0x%s spr; b 0x%s panel; b 0x%s gate; b 0x%s chr; b 0x%s wave; b 0x%s flush; b 0x%s muse }\n'%(a('inst_check'),a('update_sprites'),a('panel_sprites'),a('gate_sprites'),a('chr_update'),a('wave_step'),a('flush_dirty'),a('muse_update')),s)
open('tools/syncprof.tcl','w',encoding='utf-8').write(s)
PY
for a in "$@"; do set -- $a
  LV=$1 ROW=$2 MASK=$3 timeout 100 /d/MSX/_openMSX/openmsx.exe -machine Daewoo_CPC-400S -cart build/spacetaxi.rom -romtype ASCII16SRAM2 -command "set save_settings_on_exit false" -command "set master_volume 0" -command "set throttle off" -script tools/syncprof.tcl >/dev/null 2>&1
  python -I - $1 <<'PY'
import sys
L=sys.argv[1]
rows=[l.split() for l in open('build/syncprof_%s.txt'%L)]
syncs=[];cur=None
for t,n in rows:
    t=float(t)*1000
    if n=='S':
        if cur: syncs.append(cur)
        cur={'S':t}
    elif cur is not None: cur.setdefault(n,t)
if cur: syncs.append(cur)
def avg(a,b):
    v=[s[b]-s[a] for s in syncs if a in s and b in s]; return sum(v)/len(v) if v else 0
nxt=[b['S']-a['S'] for a,b in zip(syncs,syncs[1:])]
print('%s: syncs %d  S->S %.1f ms | slots %.2f  panel %.2f  SAT-upload %.2f  chr %.2f  flush %.2f  (work %.2f)'%(L,len(syncs),sum(nxt)/len(nxt),avg('spr','panel'),avg('panel','gate'),avg('gate','chr') or avg('gate','wave'),avg('chr','flush') or avg('wave','flush'),avg('flush','muse'),avg('S','muse')))
PY
done
