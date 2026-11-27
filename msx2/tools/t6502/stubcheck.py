"""Assemble src/game.asm + src/levels.asm with stub definitions for every platform symbol (syntax / range check only).
Usage: python -I stubcheck.py"""
import os, re, subprocess
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', '..', 'src')
text = open(os.path.join(SRC, 'game.asm')).read() + open(os.path.join(SRC, 'levels.asm')).read()
text = re.sub(r';[^'+chr(92)+'n]*', '', text)
ext = set(re.findall(r'\b(?:call|jp)(?: [a-z]+,)? *([a-z_][a-z0-9_]*)\b', text, re.I))
defined = set(re.findall(r'^([A-Za-z_][A-Za-z0-9_]*):', text, re.M))
ext = sorted(e for e in ext if e not in defined and e not in ('hl', 'nz', 'z', 'nc', 'c', 'p', 'm'))
stub = ['; build check only', 'ZP equ 0xC000', 'VIC equ 0xC100', 'SID equ 0xC140', 'CIA equ 0xC160', 'SCR equ 0xC400', 'COL equ 0xC800',
        'VARB equ 0xCC00', 'LVP equ 0xCE00', 'MUS equ 0xD200', 'SYS1 equ 0xD300', 'SYS2 equ 0xD330', 'LD0 equ 0xD340', 'LD1 equ 0xD350',
        'CHR equ 0xD400']
stub += ['EMB%d equ 0xDC00+%d' % (k, k * 16) for k in range(40)]
stub += ['        org 0x8000', '        include "game.asm"', '        include "levels.asm"']
stub += ['%s: ret' % e for e in ext]
open(os.path.join(SRC, 'stub_check.asm'), 'w').write('\n'.join(stub) + '\n')
r = subprocess.run([r'D:\MSX\__work\sjasmplus\sjasmplus.exe', '--nologo', '--raw=' + os.path.join(SRC, '..', 'build_stub.bin'), 'stub_check.asm'],
                   cwd=SRC, capture_output=True, text=True)
print(r.stdout[-1500:], r.stderr[-500:])
print('external symbols stubbed:', len(ext))
print('binary bytes:', os.path.getsize(os.path.join(SRC, '..', 'build_stub.bin')))
