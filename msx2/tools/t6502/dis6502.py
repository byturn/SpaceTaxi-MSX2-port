#!/usr/bin/env python3
"""Minimal NMOS 6502 disassembler: dis6502.py file origin_hex [start_hex [end_hex]]"""
import sys
OPS = {}
def add(m, modes):
    for mode, code in modes.items(): OPS[code] = (m, mode)
for m, base in {"ORA":0x00,"AND":0x20,"EOR":0x40,"ADC":0x60,"STA":0x80,"LDA":0xA0,"CMP":0xC0,"SBC":0xE0}.items():
    add(m, {"izx":base+1,"zp":base+5,"imm":base+9,"abs":base+13,"izy":base+17,"zpx":base+21,"aby":base+25,"abx":base+29})
for m, base in {"ASL":0x00,"ROL":0x20,"LSR":0x40,"ROR":0x60,"STX":0x80,"LDX":0xA0,"DEC":0xC0,"INC":0xE0}.items():
    add(m, {"zp":base+6,"acc":base+10,"abs":base+14,"zpx":base+22,"abx":base+30})
OPS[0x96]=("STX","zpy");OPS[0xB6]=("LDX","zpy");OPS[0xBE]=("LDX","aby");OPS[0xA2]=("LDX","imm")
for c in (0x8A,0xAA,0x98,0xA8,0xBA,0x9A,0xCA,0xE8,0x88,0xC8,0xEA,0x18,0x38,0x58,0x78,0xB8,0xD8,0xF8,0x08,0x28,0x48,0x68,0x40,0x60,0x00):
    pass
IMP={0x8A:"TXA",0xAA:"TAX",0x98:"TYA",0xA8:"TAY",0xBA:"TSX",0x9A:"TXS",0xCA:"DEX",0xE8:"INX",0x88:"DEY",0xC8:"INY",0xEA:"NOP",
 0x18:"CLC",0x38:"SEC",0x58:"CLI",0x78:"SEI",0xB8:"CLV",0xD8:"CLD",0xF8:"SED",0x08:"PHP",0x28:"PLP",0x48:"PHA",0x68:"PLA",0x40:"RTI",0x60:"RTS",0x00:"BRK"}
for c,m in IMP.items(): OPS[c]=(m,"imp")
for m,c in {"BPL":0x10,"BMI":0x30,"BVC":0x50,"BVS":0x70,"BCC":0x90,"BCS":0xB0,"BNE":0xD0,"BEQ":0xF0}.items(): OPS[c]=(m,"rel")
OPS[0x20]=("JSR","abs");OPS[0x4C]=("JMP","abs");OPS[0x6C]=("JMP","ind")
add("CPX",{"imm":0xE0,"zp":0xE4,"abs":0xEC}); add("CPY",{"imm":0xC0,"zp":0xC4,"abs":0xCC})
add("BIT",{"zp":0x24,"abs":0x2C}); add("LDY",{"imm":0xA0,"zp":0xA4,"abs":0xAC,"zpx":0xB4,"abx":0xBC}); add("STY",{"zp":0x84,"abs":0x8C,"zpx":0x94})
OPS[0xA0]=("LDY","imm")
SIZE={"imp":1,"acc":1,"imm":2,"zp":2,"zpx":2,"zpy":2,"izx":2,"izy":2,"rel":2,"abs":3,"abx":3,"aby":3,"ind":3}
FMT={"imp":"","acc":"A","imm":"#${0:02X}","zp":"${0:02X}","zpx":"${0:02X},X","zpy":"${0:02X},Y","izx":"(${0:02X},X)","izy":"(${0:02X}),Y",
 "abs":"${0:04X}","abx":"${0:04X},X","aby":"${0:04X},Y","ind":"(${0:04X})"}
def dis(data, org, start=None, end=None):
    pc = (start if start is not None else org); end = end if end is not None else org+len(data)
    out=[]
    while pc < end:
        i = pc-org; op = data[i]
        if op not in OPS: out.append(f"{pc:04X}  {op:02X}        .byte ${op:02X}"); pc+=1; continue
        m, mode = OPS[op]; n = SIZE[mode]; b = data[i+1:i+n]
        if mode=="rel": v=(pc+2+(b[0]-256 if b[0]>127 else b[0]))&0xFFFF; arg=f"${v:04X}"
        elif n==3: arg=FMT[mode].format(b[0]|b[1]<<8)
        elif n==2: arg=FMT[mode].format(b[0])
        else: arg=FMT[mode]
        out.append(f"{pc:04X}  {' '.join(f'{x:02X}' for x in [op]+list(b)):<8}  {m} {arg}")
        pc+=n
    return "\n".join(out)
if __name__=="__main__":
    d=open(sys.argv[1],'rb').read(); org=int(sys.argv[2],16)
    s=int(sys.argv[3],16) if len(sys.argv)>3 else None; e=int(sys.argv[4],16) if len(sys.argv)>4 else None
    print(dis(d,org,s,e))
