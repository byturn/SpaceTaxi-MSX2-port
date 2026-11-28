import sys,re,collections
L=sys.argv[1]
def sym(f):
    d=[]
    for l in open(f'build/{f}.sym'):
        m=re.match(r'(\S+): EQU 0x([0-9A-F]+)',l)
        if m and int(m[2],16)>=0x4000 and int(m[2],16)<0xC000: d.append((int(m[2],16),m[1]))
    return sorted(d)
S={'coll':sym('collcode'),'core':sym('core'),'plat2':sym('plat2'),'snd':sym('snd'),'hooks':sym('hooks')}
bank={3:'plat2',10:'snd',2:'hooks',9:'coll'}
def look(tab,pc):
    best='?'
    for a,n in tab:
        if a<=pc: best=n
        else: break
    return best
c=collections.Counter(); tot=0
for l in open(f'build/prof_{L}.txt'):
    b,pc=l.split(); b=int(b); pc=int(pc,16); tot+=1
    if pc<0x8000: k='core/engine:'+look(S['core'],pc)
    elif pc<0xC000: k=f'b{b}:'+look(S.get(bank.get(b),[]),pc)
    else: k='ram'
    c[k.split('.')[0] if len(sys.argv)<3 else k]+=1
for k,v in c.most_common(40): print(f'{100*v/tot:5.1f}% {k}')
