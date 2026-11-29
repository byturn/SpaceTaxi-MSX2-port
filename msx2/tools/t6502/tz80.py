#!/usr/bin/env python3
"""6502 -> Z80 translator for the C64 game Space Taxi (engine TAXI_CMD $4000-$752F, plus level hook modules).

Register map   A=A  X=C (B stays 0)  Y=E (D stays 0)  carry = Z80 carry, Z = Z, N = S
Scratch        HL, IXL, AF'.   6502 stack = Z80 stack (PHA = push af, PLA = pop hl / ld a,h).
Memory model (see docs/PORT.md)
  * the unmodified C64 engine image stays in ROM at the SAME addresses ($4000-$752F, MSX page 1): read-only data keeps its
    C64 address, so pointers built from immediates (PRINT_STRING etc.) stay valid.
  * writable C64 memory is moved to RAM blocks: zero page (ZP), screen RAM (SCR), color RAM (COL), the engine variable block
    $7100-$72FF (VARB), the level block $7D00-$80FF (LVP), a few embedded cells (EMB) and the I/O shadows (VIC/SID/CIA).
    Absolute operands are mapped statically; (zp),Y pointers are mapped at run time by `mapp` (range table `maptab`).
  * hardware / KERNAL / sound / level hooks are calls into the platform layer (see HW_* and EXT tables below).
Usage: python -I tz80.py      writes src/game.asm src/syms.inc docs/tz_report.txt
"""
import sys, os, re, collections
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from c64img import *
from dis6502 import FMT

ROOT = os.path.join(HERE, '..', '..')
N_, Z_, C_ = 1, 2, 4

# ------------------------------------------------------------------------ memory model
VARB = (0x7100, 0x7300)          # engine variable block (RAM)
LVP = (0x7D00, 0x8100)           # level block (RAM, copied per level)
SCR = (0x0400, 0x0800)
COL = (0xD800, 0xDC00)
CHR = (0x2800, 0x3000)           # charset RAM (code and level hooks redefine glyphs; writes call chr_mark)
# embedded writable cells inside the read-only image (start, end): RAM copies initialised from the ROM image
EMB = [(0x44F8, 0x450C), (0x451A, 0x4522), (0x473C, 0x4741), (0x48A4, 0x48A7), (0x4A89, 0x4BA2), (0x4D2B, 0x4D43), (0x4D49, 0x4D52),
       (0x4F4D, 0x4F4E), (0x5143, 0x5144), (0x5254, 0x526D), (0x5564, 0x556A), (0x595C, 0x59E4), (0x5A66, 0x5A67), (0x5CE8, 0x5CF2),
       (0x5D3D, 0x5D3E), (0x5DD0, 0x5DD2), (0x5E80, 0x5E9E), (0x6C1E, 0x6C2B), (0x6C72, 0x6C7D)]
# NOTE: cells inside strings that the code reads through pointers (PRINT_STRING, SPEAK) cover the WHOLE string, because `mapp` maps the pointer base only

# platform replaces these engine routines (address -> Z80 symbol, called with `call`, the original body is not translated)
REPLACED = {
    0x4033: 'plat_raster_off', 0x404B: 'plat_wait_vblank', 0x4092: 'plat_sid_init', 0x4101: 'plat_delay', 0x44CF: 'plat_wait_song', 0x44E1: 'plat_stop_music',
}
# JSR/JMP to addresses outside the engine
EXT = {
    0x7D66: 'hook_66', 0x7D69: 'hook_69', 0x7D6C: 'hook_6C', 0x7D6F: 'hook_6F', 0x7D72: 'hook_72', 0x7D75: 'hook_75',
    0x9802: 'voice_speak', 0xCB00: 'music_play_sel', 0xCB02: 'music_play', 0xCC00: 'music_init',
    0xFFB7: 'k_readst', 0xFFBA: 'k_setlfs', 0xFFBD: 'k_setnam', 0xFFC0: 'k_open', 0xFFC3: 'k_close', 0xFFC6: 'k_chkin',
    0xFFC9: 'k_chkout', 0xFFCC: 'k_clrchn', 0xFFD2: 'k_chrout', 0xFFD5: 'k_load', 0xFFD8: 'k_save', 0xFFE1: 'k_stop',
    0xFFE4: 'k_getin', 0xFFE7: 'k_clall',
}
EMB_473C = [k for k, (a, b) in enumerate(EMB) if a == 0x473C][0]
# hand-patched code spans: start -> (z80 lines, continue at address or None = end of flow)
PATCH = {
    # fn_42BC: copy ($61) -> ($63), the count in $65/$66 (0 = 65536), forward byte by byte: LDIR; into the screen / colour RAM only the bytes that change are written and flagged
    0x42BC: (['exx',
              'ld hl,(ZP+0x61)', 'call mapp', 'push hl', 'ld hl,(ZP+0x63)', 'call mapp', 'ex de,hl', 'pop hl', 'ld bc,(ZP+0x65)', 'push bc',
              'ld a,d', 'sub SCR >> 8', 'cp 4', 'jr c,cp42bc', 'ld a,d', 'sub COL >> 8', 'cp 4', 'jr c,cp42bc',
              'ldir', 'jr cd42bc',
              '@cp42bc:', 'ld a,(de)', 'cp (hl)', 'jr z,cs42bc', 'ld a,(hl)', 'ld (de),a', 'ex de,hl', 'call dirty_hl', 'ex de,hl',
              '@cs42bc:', 'inc hl', 'inc de', 'dec bc', 'ld a,b', 'or c', 'jr nz,cp42bc',
              '@cd42bc:', 'ld a,(ZP+0x64)', 'sub 4', 'cp 4', 'jr nc,cn42bc',      # a block of 1000 or more bytes into the screen = a level screen: all cells are flagged (full redraw, page mode / palette decision)
              'pop bc', 'push bc', 'ld hl,-0x03E8', 'add hl,bc', 'jr nc,cn42bc',
              'ld hl,DIRTYMAP', 'ld de,DIRTYMAP+1', 'ld bc,124', 'ld (hl),0xFF', 'ldir', 'ld hl,1000', 'ld (dirty_cnt),hl', 'ld a,1', 'ld (dq_full),a',
              '@cn42bc:', 'pop bc', 'ld hl,(ZP+0x61)', 'add hl,bc', 'ld (ZP+0x61),hl', 'ld hl,(ZP+0x63)', 'add hl,bc', 'ld (ZP+0x63),hl',
              'xor a', 'ld (ZP+0x65),a', 'ld (ZP+0x66),a', 'exx', 'ld e,0', 'ret'], None),
    # ---- native versions of the engine's busiest small routines (the translated registers: X = BC with B = 0, Y = DE with D = 0, A; the alternate set is free)
    # FUN_4293: the sprite shadow ($71A7 positions, $719F colours, $7197 pointers, $718D X bit 8, $7196 enable) -> the VIC registers / sprite pointers
    0x4293: (['exx',
              'ld hl,VARB+0x00A7', 'ld de,VIC+0x00', 'ld bc,16', 'ldir',
              'ld hl,VARB+0x009F', 'ld de,VIC+0x27', 'ld bc,8', 'ldir',
              'ld hl,VARB+0x0097', 'ld de,SCR+0x03F8', 'ld bc,8', 'ldir',
              'ld a,(VARB+0x008D)', 'ld (VIC+0x10),a', 'ld a,(VARB+0x0096)', 'ld (VIC+0x15),a',
              'exx', 'ld c,0xFF', 'ret'], None),
    # FUN_4253 (+ FUN_427f): the two sprite flag tables ($718E, $7185: 8 bytes) are packed into a bit mask (byte 9), the positions interleaved into $71A7
    0x4253: (['exx',
              'ld hl,VARB+0x008E', 'call mpk4253', 'ld hl,VARB+0x0085', 'call mpk4253', 'ld (ZP+0x63),a',
              'ld hl,VARB+0x0075', 'ld de,VARB+0x007D', 'ld ix,VARB+0x00A7', 'ld b,8',
              '@il4253:', 'ld a,(hl)', 'ld (ix+0),a', 'ld a,(de)', 'ld (ix+1),a', 'inc hl', 'inc de', 'inc ix', 'inc ix', 'djnz il4253',
              'ld a,0x85', 'ld (ZP+0x61),a', 'ld a,0x71', 'ld (ZP+0x62),a',
              'exx', 'ld c,0xFF', 'ld e,0xFF', 'ret',
              '@mpk4253:', 'ld c,0', 'ld b,8',
              '@mpl4253:', 'ld a,(hl)', 'inc hl', 'neg', 'rr c', 'djnz mpl4253', 'ld a,c', 'ld (hl),a', 'ret'], None),
    # fn_411B: sprite X position (16 bit: $7175,X and the bit 8 in $7185,X) += the signed byte in A
    0x411B: (['ld (ZP+0x63),a',
              'ld hl,VARB+0x0075', 'add hl,bc', 'ld a,(hl)', 'ld (ZP+0x61),a',
              'ld hl,VARB+0x0085', 'add hl,bc', 'ld a,(hl)', 'ld (ZP+0x62),a',
              'exx', 'ld hl,(ZP+0x61)', 'ld a,(ZP+0x63)', 'ld e,a', 'add a,a', 'sbc a,a', 'ld d,a', 'add hl,de', 'ld (ZP+0x61),hl', 'ld a,d', 'ld (ZP+0x64),a', 'exx',
              'ld hl,VARB+0x0075', 'add hl,bc', 'ld a,(ZP+0x61)', 'ld (hl),a',
              'ld hl,VARB+0x0085', 'add hl,bc', 'ld a,(ZP+0x62)', 'ld (hl),a', 'ret'], None),
    # PRINT_STRING_XY: A = colour, X = column, Y = row, string at ($68) from the index in $71B8 up to a code below 6 or above $85 (CMP #6 / BPL: the result must be positive), each character AND $71BB OR $71BC -> screen and colour RAM;
    # the screen and colour pointers and the string are mapped once (not at every character)
    0x41C2: (['ld (ZP+0x6A),a',
              'ld a,e', 'ld (ZP+0x63),a', 'ld a,c', 'ld (ZP+0x64),a',
              'exx', 'ld a,(ZP+0x63)', 'ld l,a', 'ld h,0', 'add hl,hl', 'add hl,hl', 'add hl,hl', 'ld d,h', 'ld e,l', 'add hl,hl', 'add hl,hl', 'add hl,de',
              'ld a,(ZP+0x64)', 'ld e,a', 'ld d,0', 'add hl,de', 'ld (ZP+0x61),hl',
              'ld a,l', 'ld (ZP+0x00FB),a', 'ld (ZP+0x00FD),a', 'ld a,(VARB+0x00B7)', 'add a,h', 'ld (ZP+0x00FC),a', 'ld a,h', 'add a,0xD8', 'ld (ZP+0x00FE),a',
              'ld hl,(ZP+0x00FD)', 'call mapp', 'push hl',
              'ld hl,(ZP+0x00FB)', 'call mapp', 'push hl',
              'ld hl,(ZP+0x68)', 'call mapp', 'ld a,(VARB+0x00B8)', 'ld e,a', 'ld d,0', 'add hl,de', 'ex de,hl',
              'pop hl',
              'ld a,(VARB+0x00BB)', 'ld ixh,a', 'ld a,(VARB+0x00BC)', 'ld ixl,a', 'ld b,0',
              '@ps41c2:', 'ld a,(de)', 'cp 6', 'jr c,pe41c2', 'cp 0x86', 'jr nc,pe41c2', 'and ixh', 'or ixl', 'cp (hl)', 'jr z,pz41c2', 'ld (hl),a', 'call dirty_hl', '@pz41c2:', 'inc hl', 'inc de', 'inc b', 'jr ps41c2',
              '@pe41c2:', "ex af,af'", 'ld a,b', 'ld (VARB+0x00BA),a', 'ld hl,VARB+0x00B8', 'add a,(hl)', 'ld (ZP+0x65),a', 'ld a,b', 'or a', 'jr z,pf41c2',
              'pop hl', 'ld a,(ZP+0x6A)', 'ld c,a', '@pc41c2:', 'ld a,c', 'cp (hl)', 'jr z,pd41c2', 'ld (hl),a', 'call dirty_hl', '@pd41c2:', 'inc hl', 'djnz pc41c2', 'jr pg41c2',
              '@pf41c2:', 'pop hl',
              '@pg41c2:', "ex af,af'", 'exx', 'ld c,0', 'ld hl,ZP+0x65', 'ld e,(hl)', 'ret'], None),
    # FUN_63d0 (the barrier glyph $67 rotates one dot per call, once per engine iteration): every second call only, the animation runs at half speed (less redrawing / conversion work)
    0x63D0: (['ld a,(0xF0D3)           ; SPRRAM + 0D3h: toggles at every call', 'xor 1', 'ld (0xF0D3),a', 'ret nz', 'ld c,0x07'], 0x63D2),
    # fn_4056: A * ZP_ARG_B ($63/$64) -> ZP_ARG_A ($61/$62) by shift and add (the engine's screen address calculation row * 40 + column, used for every cell it pokes or prints);
    # native (the alternate registers: X = C, Y = E, D = 0 of the translated code stay): the multiplicand ends up shifted left by 8 and $66 = 0 like after the original loop ($65 was scrap)
    0x4056: (['exx', 'ld c,a', 'ld de,(ZP+0x63)', 'ld hl,0', 'ld b,8',
              '@mul56_l:', 'srl c', 'jr nc,mul56_n', 'add hl,de', '@mul56_n:', 'sla e', 'rl d', 'djnz mul56_l',
              'ld (ZP+0x61),hl', 'ld (ZP+0x63),de', 'xor a', 'ld (ZP+0x66),a', 'exx', 'ret'], None),
    0x4741: (['pop hl', 'ld (EMB%d),hl      ; caller return address' % EMB_473C, 'call l_477A'], 0x4750),
    0x476D: (['ld hl,(EMB%d)' % EMB_473C, 'jp (hl)       ; back to the caller (was TXS + PHA/PHA/RTS)'], None),
    0x5D3D: (['ld a,0xEA', 'ld (ZP+0x11),a        ; drive check result: START_FLAG_2 ($16) + ZP $11 must be 0 (no drive in the port)', 'ret'], None),
    0x5F40: (['ld a,(cheat_end)', 'or a', 'jr z,cz5f40', 'ld a,(VARB+0x011C)', 'or a', 'jr nz,cz5f40', 'xor a', 'ld (cheat_end),a', 'jp l_5A67     ; CTRL + Z: BONUS_SCREEN, the ending', '@cz5f40:', 'ld a,(VARB+0x0064)', 'inc a', 'dec a'], 0x5F43),
    0x4FCB: (['call plat_pause_poll        ; F1 pauses (the C64 SHIFT / SHIFT LOCK): toggles bit 0 of $028D and waits for frames while paused', 'ld a,(SYS1+0x1D)'], 0x4FCE),
    0x4FC8: (['ld a,1', 'ld (hs_erase),a        ; F5 on the instructions screen: the engine clears the table and SAVEs it; the SAVE erases our PAC records instead', 'jp l_4E11'], None),
    0x6BE7: (['ld a,(cheat_next)', 'or a', 'jr z,cn6be7', 'xor a', 'ld (cheat_next),a', 'jp l_6BFB      ; LOCUS cheat: as if the taxi had left through the top', '@cn6be7:', 'ld a,(SYS1+0x1D)'], 0x6BEA),
    0x5EB3: (['; drive check enable (STA $5CBD,X with X=$80 patches $5D3D): not needed, there is no drive'], 0x5EB6),
    0x62B3: (['jp plat_exit        ; was JMP ($A000): BASIC cold start'], None),
    # busy loops that poll the joystick without a frame wait (the C64 shows the screen by itself, here the screen is only refreshed by a frame sync):
    0x4CF8: (['ld a,0x01          ; high score screen, PRESS FIRE text colour: black on the C64 (light blue background); the background is black here'], 0x4CFA),
    0x4CFD: (['call plat_wait_vblank', 'call hw_rd_joy      ; high score screen: wait for fire'], 0x4D00),
    0x5006: (['call plat_wait_vblank', 'call hw_rd_joy'], 0x5009),
}
# level specific patches (the level modules share the addresses 7D66..): unit name -> {start: (z80 lines, continue at address or None)}
# level U: the 6 layers of obstacles (2 rows each) were all shifted in the same call (every 16th call of the hook, 12 rows of 38 cells with 2 writes each);
# the layers are shifted in 6 different calls of the 16 (at the same rate), one layer per call: the cost is spread over the frames
MODPATCH = {
    # level T: the chain conveyors move 18 cells of 4 screen and 4 colour rows by one: native loops, only the cells that change are written (and flagged)
    'level T': {
        0x7E00: (['exx', 'ld a,(LVP+0x009C)', 'add a,0x12', 'ld e,a', 'ld d,0', 'ld hl,SCR+0x00C8', 'add hl,de', 'ld b,18', 'call tshr_t', 'ld hl,SCR+0x0190', 'add hl,de', 'ld b,18', 'call tshr_t', 'ld hl,SCR+0x0258', 'add hl,de', 'ld b,18', 'call tshr_t', 'ld hl,SCR+0x0320', 'add hl,de', 'ld b,18', 'call tshr_t', 'ld hl,COL+0x00C8', 'add hl,de', 'ld b,18', 'call tshr_t', 'ld hl,COL+0x0190', 'add hl,de', 'ld b,18', 'call tshr_t', 'ld hl,COL+0x0258', 'add hl,de', 'ld b,18', 'call tshr_t', 'ld hl,COL+0x0320', 'add hl,de', 'ld b,18', 'call tshr_t', 'jr tdone_t', '@tshr_t:', '@tsl_t:', 'dec hl', 'ld a,(hl)', 'inc hl', 'cp (hl)', 'jr z,tsn_t', 'ld (hl),a', 'call dirty_hl', '@tsn_t:', 'dec hl', 'djnz tsl_t', 'ret', '@tdone_t:', 'exx'], 0x7E36),
        0x7EA9: (['exx', 'ld a,(LVP+0x009C)', 'ld e,a', 'ld d,0', 'ld hl,SCR+0x00C8-1', 'add hl,de', 'ld b,18', 'call tshl_t', 'ld hl,SCR+0x0190-1', 'add hl,de', 'ld b,18', 'call tshl_t', 'ld hl,SCR+0x0258-1', 'add hl,de', 'ld b,18', 'call tshl_t', 'ld hl,SCR+0x0320-1', 'add hl,de', 'ld b,18', 'call tshl_t', 'ld hl,COL+0x00C8-1', 'add hl,de', 'ld b,18', 'call tshl_t', 'ld hl,COL+0x0190-1', 'add hl,de', 'ld b,18', 'call tshl_t', 'ld hl,COL+0x0258-1', 'add hl,de', 'ld b,18', 'call tshl_t', 'ld hl,COL+0x0320-1', 'add hl,de', 'ld b,18', 'call tshl_t', 'jr tdn2_t', '@tshl_t:', '@tll_t:', 'inc hl', 'ld a,(hl)', 'dec hl', 'cp (hl)', 'jr z,tln_t', 'ld (hl),a', 'call dirty_hl', '@tln_t:', 'inc hl', 'djnz tll_t', 'ret', '@tdn2_t:', 'exx'], 0x7EE0),
    },
    # ELECTROIDS: the four conveyor rows rotate their 38 cells (screen and colour RAM) by one; only the cells that change are written (and redrawn)
    'level B': {
        0x7DD1: (['ld hl,SCR+0x00C9', 'ld a,(hl)', 'ld (ZP+0x63),a', 'ld b,37', '@mB_a1:', 'inc hl', 'ld a,(hl)', 'dec hl', 'cp (hl)', 'jr z,mB_a2', 'ld (hl),a', 'call dirty_hl', '@mB_a2:', 'inc hl', 'djnz mB_a1', 'ld a,(ZP+0x63)', 'cp (hl)', 'jr z,mB_a3', 'ld (hl),a', 'call dirty_hl', '@mB_a3:', 'ld hl,COL+0x00C9', 'ld a,(hl)', 'ld (ZP+0x64),a', 'ld b,37', '@mB_a4:', 'inc hl', 'ld a,(hl)', 'dec hl', 'cp (hl)', 'jr z,mB_a5', 'ld (hl),a', 'call dirty_hl', '@mB_a5:', 'inc hl', 'djnz mB_a4', 'ld a,(ZP+0x64)', 'cp (hl)', 'jr z,mB_a6', 'ld (hl),a', 'call dirty_hl', '@mB_a6:'], 0x7DF4),
        0x7DF4: (['ld hl,SCR+0x0209', 'ld a,(hl)', 'ld (ZP+0x63),a', 'ld b,37', '@mB_b1:', 'inc hl', 'ld a,(hl)', 'dec hl', 'cp (hl)', 'jr z,mB_b2', 'ld (hl),a', 'call dirty_hl', '@mB_b2:', 'inc hl', 'djnz mB_b1', 'ld a,(ZP+0x63)', 'cp (hl)', 'jr z,mB_b3', 'ld (hl),a', 'call dirty_hl', '@mB_b3:', 'ld hl,COL+0x0209', 'ld a,(hl)', 'ld (ZP+0x64),a', 'ld b,37', '@mB_b4:', 'inc hl', 'ld a,(hl)', 'dec hl', 'cp (hl)', 'jr z,mB_b5', 'ld (hl),a', 'call dirty_hl', '@mB_b5:', 'inc hl', 'djnz mB_b4', 'ld a,(ZP+0x64)', 'cp (hl)', 'jr z,mB_b6', 'ld (hl),a', 'call dirty_hl', '@mB_b6:'], 0x7E17),
        0x7E1F: (['ld hl,SCR+0x0169', 'ld a,(hl)', 'ld (ZP+0x63),a', 'ld b,37', '@mB_c1:', 'inc hl', 'ld a,(hl)', 'dec hl', 'cp (hl)', 'jr z,mB_c2', 'ld (hl),a', 'call dirty_hl', '@mB_c2:', 'inc hl', 'djnz mB_c1', 'ld a,(ZP+0x63)', 'cp (hl)', 'jr z,mB_c3', 'ld (hl),a', 'call dirty_hl', '@mB_c3:', 'ld hl,COL+0x0169', 'ld a,(hl)', 'ld (ZP+0x64),a', 'ld b,37', '@mB_c4:', 'inc hl', 'ld a,(hl)', 'dec hl', 'cp (hl)', 'jr z,mB_c5', 'ld (hl),a', 'call dirty_hl', '@mB_c5:', 'inc hl', 'djnz mB_c4', 'ld a,(ZP+0x64)', 'cp (hl)', 'jr z,mB_c6', 'ld (hl),a', 'call dirty_hl', '@mB_c6:'], 0x7E42),
        0x7E42: (['ld hl,SCR+0x02A9', 'ld a,(hl)', 'ld (ZP+0x63),a', 'ld b,37', '@mB_d1:', 'inc hl', 'ld a,(hl)', 'dec hl', 'cp (hl)', 'jr z,mB_d2', 'ld (hl),a', 'call dirty_hl', '@mB_d2:', 'inc hl', 'djnz mB_d1', 'ld a,(ZP+0x63)', 'cp (hl)', 'jr z,mB_d3', 'ld (hl),a', 'call dirty_hl', '@mB_d3:', 'ld hl,COL+0x02A9', 'ld a,(hl)', 'ld (ZP+0x64),a', 'ld b,37', '@mB_d4:', 'inc hl', 'ld a,(hl)', 'dec hl', 'cp (hl)', 'jr z,mB_d5', 'ld (hl),a', 'call dirty_hl', '@mB_d5:', 'inc hl', 'djnz mB_d4', 'ld a,(ZP+0x64)', 'cp (hl)', 'jr z,mB_d6', 'ld (hl),a', 'call dirty_hl', '@mB_d6:'], 0x7E65),
    },
    'level U': {
        0x7DA9: (['ld a,(LVP+0x00E2)', 'and 0x0F', 'or a', 'jr z,mU_ph0', 'cp 3', 'jr z,mU_ph1', 'cp 5', 'jr z,mU_ph2', 'cp 8', 'jr z,mU_ph3',
                  'cp 11', 'jr z,mU_ph4', 'cp 13', 'jr z,mU_ph5', 'ret',
                  '@mU_ph0:', 'xor a', 'jr mU_phg', '@mU_ph1:', 'ld a,1', 'jr mU_phg', '@mU_ph2:', 'ld a,2', 'jr mU_phg', '@mU_ph3:', 'ld a,3', 'jr mU_phg',
                  '@mU_ph4:', 'ld a,4', 'jr mU_phg', '@mU_ph5:', 'ld a,5',
                  '@mU_phg:', 'ld (LVP+0x00E4),a            ; the layer of this call'], 0x7DB1),
        0x7DBC: (['ld a,(LVP+0x00E4)', 'add a,a', 'add a,6', 'ld (LVP+0x00E3),a      ; first row of the layer'], 0x7DC1),
        0x7DDD: (['ld ixl,a', 'ld a,(LVP+0x00E4)', 'add a,a', 'add a,8', 'cp ixl      ; Z: both rows of the layer done'], 0x7DDF),
        # the two shift routines (rotate the 38 cells 1..38 of a row of the screen and of the colour RAM by one): native loops, the row pointers $61 / $68 are mapped ONCE
        # (the 6502 loops mapped them at every access), a cell is only written (and redrawn) when its value changes
        0x7E11: (['ld hl,(ZP+0x61)', 'call mapp', 'push hl', 'pop ix', 'ld hl,(ZP+0x68)', 'call mapp', 'push hl', 'pop iy',
                  'push ix', 'pop hl', 'inc hl', 'ld a,(hl)', 'ld (ZP+0x63),a', 'ld b,37',
                  '@mU_sl1:', 'inc hl', 'ld a,(hl)', 'dec hl', 'cp (hl)', 'jr z,mU_sl2', 'ld (hl),a', 'call dirty_hl', '@mU_sl2:', 'inc hl', 'djnz mU_sl1',
                  'ld a,(ZP+0x63)', 'cp (hl)', 'jr z,mU_sl3', 'ld (hl),a', 'call dirty_hl',
                  '@mU_sl3:', 'push iy', 'pop hl', 'inc hl', 'ld a,(hl)', 'ld (ZP+0x64),a', 'ld b,37',
                  '@mU_sl4:', 'inc hl', 'ld a,(hl)', 'dec hl', 'cp (hl)', 'jr z,mU_sl5', 'ld (hl),a', 'call dirty_hl', '@mU_sl5:', 'inc hl', 'djnz mU_sl4',
                  'ld a,(ZP+0x64)', 'cp (hl)', 'ret z', 'ld (hl),a', 'call dirty_hl', 'ret'], None),
        0x7E38: (['ld hl,(ZP+0x61)', 'call mapp', 'push hl', 'pop ix', 'ld hl,(ZP+0x68)', 'call mapp', 'push hl', 'pop iy',
                  'push ix', 'pop hl', 'ld de,38', 'add hl,de', 'ld a,(hl)', 'ld (ZP+0x63),a', 'ld b,37',
                  '@mU_sr1:', 'dec hl', 'ld a,(hl)', 'inc hl', 'cp (hl)', 'jr z,mU_sr2', 'ld (hl),a', 'call dirty_hl', '@mU_sr2:', 'dec hl', 'djnz mU_sr1',
                  'ld a,(ZP+0x63)', 'cp (hl)', 'jr z,mU_sr3', 'ld (hl),a', 'call dirty_hl',
                  '@mU_sr3:', 'push iy', 'pop hl', 'ld de,38', 'add hl,de', 'ld a,(hl)', 'ld (ZP+0x64),a', 'ld b,37',
                  '@mU_sr4:', 'dec hl', 'ld a,(hl)', 'inc hl', 'cp (hl)', 'jr z,mU_sr5', 'ld (hl),a', 'call dirty_hl', '@mU_sr5:', 'dec hl', 'djnz mU_sr4',
                  'ld a,(ZP+0x64)', 'cp (hl)', 'ret z', 'ld (hl),a', 'call dirty_hl', 'ret'], None),
    },
}
# special reads of hardware registers: address -> z80 lines leaving the value in A
HW_READ = {0xD011: ['call hw_rd_d011'], 0xD012: ['call hw_rd_d012'], 0xD019: ['call hw_rd_d019'],
           0xD01E: ['call hw_rd_collide_ss'], 0xD01F: ['call hw_rd_collide_sb'], 0xDC00: ['call hw_rd_joy'],
           0xDC01: ['call hw_rd_keys'], 0xD41B: ['call hw_rd_sid_rnd']}


TINY = [(0x0270, 0x0298, 'SYS1'), (0x033C, 0x0340, 'SYS2'),
        (0x0900, 0x0910, 'LD0'), (0x1770, 0x1780, 'LD1')]   # LD0/LD1: first bytes of files the loader reads (platform fills them)     # KERNAL variables the engine pokes (keyboard buffer count, repeat flag, temp)


def region(a):
    if a < 0x100: return 'zp'
    for ts, te, tn in TINY:
        if ts <= a < te: return 'tiny'
    if CHR[0] <= a < CHR[1]: return 'chr'
    if SCR[0] <= a < SCR[1]: return 'scr'
    if COL[0] <= a < COL[1]: return 'col'
    if 0xD000 <= a < 0xD040: return 'vic'
    if 0xD400 <= a < 0xD420: return 'sid'
    if 0xDC00 <= a < 0xDC10: return 'cia'
    if 0xCB00 <= a < 0xCC00: return 'mus'
    if VARB[0] <= a < VARB[1]: return 'varb'
    if LVP[0] <= a < LVP[1]: return 'lvp'
    for s, e in EMB:
        if s <= a < e: return 'emb'
    if ENGINE_START <= a < ENGINE_END: return 'rom'
    return None


LAB = labels()
mem = image('A')
_a, _d = load_prg('HISCORES_TAXI')                           # the default high score table of the disk (the engine image holds leftover source text there)
mem[_a:_a + len(_d)] = _d
ENG_ROOTS = [0x4000] + [mem[a + 1] | mem[a + 2] << 8 for a in range(0x4000, 0x4060, 3) if mem[a] == 0x4C] + [0x5E9F] + \
    [int(x, 16) for x in open(os.path.join(GHS, 'entries.txt')).read().split()] + [0x477A] + [a for a in range(0x4000, 0x4033, 3) if mem[a] == 0x4C]     # menu loop (called from a patch), engine vector table


class Unit:
    """one translation unit: the engine, or a level hook module"""

    def __init__(self, name, mem, roots, lo, hi, prefix, ext=None, extra_ret=None, hook_live=None):
        self.name, self.mem, self.lo, self.hi, self.px = name, mem, lo, hi, prefix
        self.ext, self.extra_ret, self.hook_live = ext, extra_ret or {}, hook_live or {}
        self.code = {}
        work = list(roots)
        self.targets = set(roots)
        self.problems = []
        while work:
            a = work.pop()
            while True:
                if a in self.code or a in REPLACED: break
                pt = MODPATCH.get(self.name, {}).get(a) or PATCH.get(a)
                if pt:
                    ln, cont = pt
                    self.code[a] = ('P', ln, cont)
                    if cont is None: break
                    a = cont
                    continue
                if not lo <= a < hi: self.problems.append('flow leaves unit at %04X' % a); break
                i = decode(mem, a)
                if i is None: self.problems.append('bad opcode at %04X: %02X' % (a, mem[a])); break
                self.code[a] = i
                if i.op == 'JSR':
                    if i.tgt in EXT or i.tgt in REPLACED: pass
                    elif lo <= i.tgt < hi: work.append(i.tgt)
                    elif lo >= MOD_START and ENGINE_START <= i.tgt < ENGINE_END: pass       # module calls an engine routine
                    else: self.problems.append('JSR %04X at %04X not mapped' % (i.tgt, a))
                elif i.op == 'JMP':
                    if i.mode == 'ind': self.problems.append('indirect JMP at %04X' % a); break
                    if i.tgt in EXT or i.tgt in REPLACED: pass
                    elif lo >= MOD_START and ENGINE_START <= i.tgt < ENGINE_END: pass
                    else: work.append(i.tgt)
                    break
                elif i.mode == 'rel': work.append(i.tgt)
                if i.op in ('RTS', 'RTI', 'BRK'): break
                a += i.size
        self.order = sorted(self.code)
        for a in self.order:
            v = self.code[a]
            if isinstance(v, tuple):
                if v[2] is not None: self.targets.add(v[2])
                continue
            if v.tgt is not None and v.tgt in self.code: self.targets.add(v.tgt)
        for a in PATCH: self.targets.add(a)
        for a in MODPATCH.get(self.name, {}): self.targets.add(a)
        self.subs = {r for r in roots} | {v.tgt for v in self.code.values() if not isinstance(v, tuple) and v.op == 'JSR' and v.tgt in self.code}
        self.liveness()
        self.used_regs = collections.defaultdict(set)

    # ---- flag liveness (as in the Sabotage translator)
    def nxt(self, a):
        v = self.code[a]
        return v[2] if isinstance(v, tuple) else a + v.size

    def succs(self, a):
        v = self.code[a]
        if isinstance(v, tuple): return [v[2]] if v[2] is not None and v[2] in self.code else []
        if v.op in ('RTS', 'RTI', 'BRK'): return []
        if v.op == 'JMP': return [v.tgt] if v.tgt in self.code else []
        if v.mode == 'rel': return [x for x in (v.tgt, a + 2) if x in self.code]
        n = a + v.size
        return [n] if n in self.code else []

    def liveness(self):
        USES, DEFS = collections.defaultdict(int), collections.defaultdict(int)
        for m in ('ADC', 'SBC', 'ROL', 'ROR'): USES[m] = C_; DEFS[m] = N_ | Z_ | C_
        for m in ('CMP', 'CPX', 'CPY', 'ASL', 'LSR'): DEFS[m] = N_ | Z_ | C_
        for m in ('LDA', 'LDX', 'LDY', 'TAX', 'TAY', 'TXA', 'TYA', 'AND', 'ORA', 'EOR', 'INC', 'DEC', 'INX', 'INY', 'DEX', 'DEY', 'PLA'):
            DEFS[m] = N_ | Z_
        DEFS['CLC'] = DEFS['SEC'] = C_
        USES['BCC'] = USES['BCS'] = C_; USES['BEQ'] = USES['BNE'] = Z_; USES['BPL'] = USES['BMI'] = N_
        self.USES, self.DEFS = USES, DEFS
        code = self.code
        ud = lambda v: (0, N_ | Z_ | C_) if isinstance(v, tuple) else (USES[v.op], DEFS[v.op])
        li = {a: 0 for a in code}
        lo_ = {a: 0 for a in code}
        ret_live = collections.defaultdict(int, self.extra_ret)      # flags live after calls made from other units (level hooks calling the engine)
        members = collections.defaultdict(set)
        for s in self.subs:
            seen, st = set(), [s]
            while st:
                x = st.pop()
                if x in seen or x not in code: continue
                seen.add(x)
                v = code[x]
                if not isinstance(v, tuple) and v.op == 'RTS': members[x].add(s)
                st.extend(self.succs(x))
        ch = True
        while ch:
            ch = False
            for a in reversed(self.order):
                v = code[a]
                if not isinstance(v, tuple) and v.op == 'RTS':
                    lw = 0
                    for s in members[a]: lw |= ret_live[s]
                else:
                    lw = 0
                    for s in self.succs(a): lw |= li[s]
                u, d = ud(v)
                lin = u | (lw & ~d)
                if not isinstance(v, tuple) and v.op == 'JSR' and v.tgt in self.hook_live:
                    lin = self.hook_live[v.tgt]            # call of a level hook: flags the hook code reads at its entry (union over all levels)
                if not isinstance(v, tuple) and v.op in ('JSR', 'JMP') and v.tgt not in code and self.ext is not None and v.tgt in self.ext.live_in:
                    lin = self.ext.live_in[v.tgt]          # call/tail-jump into the engine: flags the engine routine reads
                if not isinstance(v, tuple) and v.op == 'JSR' and v.tgt in code:
                    lin = li[v.tgt]            # flags the callee reads from its caller (e.g. ROR using the incoming carry); flags after the call are the callee's business (ret_live)
                if lw != lo_[a] or lin != li[a]: lo_[a] = lw; li[a] = lin; ch = True
                if not isinstance(v, tuple) and v.op == 'JSR' and v.tgt in code:
                    f = li.get(a + 3, 0)
                    if f & ~ret_live[v.tgt]: ret_live[v.tgt] |= f; ch = True
        self.live_in, self.live_out = li, lo_

    # ---- operand mapping
    def ref(self, A):
        """Z80 expression for the C64 address A used as an absolute operand"""
        r = region(A)
        if r == 'zp': return 'ZP+0x%02X' % A
        if r == 'chr': return 'CHR+0x%04X' % (A - CHR[0])
        if r == 'scr': return 'SCR+0x%04X' % (A - SCR[0])
        if r == 'col': return 'COL+0x%04X' % (A - COL[0])
        if r == 'vic': return 'VIC+0x%02X' % (A - 0xD000)
        if r == 'sid': return 'SID+0x%02X' % (A - 0xD400)
        if r == 'cia': return 'CIA+0x%02X' % (A - 0xDC00)
        if r == 'tiny':
            for ts, te, tn in TINY:
                if ts <= A < te: return '%s+0x%02X' % (tn, A - ts)
        if r == 'mus': return 'MUS+0x%02X' % (A - 0xCB00)
        if r == 'varb': return 'VARB+0x%04X' % (A - VARB[0])
        if r == 'lvp': return 'LVP+0x%04X' % (A - LVP[0])
        if r == 'emb':
            for k, (s, e) in enumerate(EMB):
                if s <= A < e: return 'EMB%d+0x%02X' % (k, A - s)
        if r == 'rom': return '0x%04X' % A
        raise SystemExit('operand address %04X is not mapped (%s)' % (A, self.name))


def lname(u, a):
    return u.px + ('%04X' % a)


def setnz(u, reg, a):
    lo = u.live_out[a]
    if not lo & (N_ | Z_): return []
    if reg == 'a' and not lo & C_: return ['or a']
    return ['inc %s' % reg, 'dec %s' % reg]


def fuse_ok(u, a):
    n = u.nxt(a)
    chain = []
    while n in u.code and not isinstance(u.code[n], tuple):
        v = u.code[n]
        if n in u.targets and chain: break
        if v.op in ('BEQ', 'BNE', 'BPL', 'BMI', 'BCC', 'BCS'):
            chain.append(n)
            for s in u.succs(n):
                if u.live_in[s] & C_ and s != u.nxt(n): return None
            n = n + 2
            continue
        break
    if not chain: return None
    if u.live_in.get(n, 0) & C_ and n not in chain: return None
    return chain


def hl_for(u, i, wrap, st):
    """lines that leave the operand address in HL"""
    m = i.mode
    if m == 'izy':
        if st['hlc'] == ('izy', i.arg): return []
        L = ['ld hl,(%s)' % u.ref(i.arg), 'call mapp', 'add hl,de']
        if wrap: L = ["ex af,af'"] + L + ["ex af,af'"]        # carry is live: keep it (and A) in the alternate set while the address is computed
        st['hlc'] = ('izy', i.arg)
        return L
    base = u.ref(i.arg)
    if m in ('zp', 'abs'): L = ['ld hl,%s' % base]
    elif m in ('zpx', 'abx'): L = ['ld hl,%s' % base, 'add hl,bc']
    elif m in ('zpy', 'aby'): L = ['ld hl,%s' % base, 'add hl,de']
    else: raise SystemExit('mode %s at %04X' % (m, i.a))
    if wrap and ('add hl' in L[-1]): L = ["ex af,af'"] + L + ["ex af,af'"]
    return L


def hw_write(u, i):
    r = region(i.arg)
    return r in ('vic', 'sid', 'cia')


WRITE_OPS = ('STA', 'STX', 'STY', 'INC', 'DEC', 'ASL', 'LSR', 'ROL', 'ROR')


def tr(u, i, st):
    L = tr0(u, i, st)
    if i.op in WRITE_OPS and i.mode in ('abs', 'abx', 'aby', 'izy', 'zp', 'zpx', 'zpy') and i.arg is not None:
        r = region(i.arg) if i.mode != 'izy' else 'izy'
        if r in ('scr', 'col') and i.mode in ('abs', 'zp'):
            L = L + ['ld hl,%s' % u.ref(i.arg), 'call dirty_hl']          # HL = address written (SCR/COL cell changed: the display redraws it)
        elif r in ('scr', 'col') and i.mode in ('abx', 'aby'):
            L = L + ['call dirty_hl']                                          # indexed: HL still holds the address
        elif r == 'izy':
            L = L + ['call dirty_hl']                                          # run-time pointer: dirty_hl range-checks HL
    if i.mode in ('abs', 'abx', 'aby') and i.arg is not None and region(i.arg) == 'chr' and i.op in ('STA', 'STX', 'STY', 'INC', 'DEC', 'ASL', 'LSR', 'ROL', 'ROR'):
        if i.mode == 'abs': L = L + ['ld hl,%s' % u.ref(i.arg)]
        L = L + ['call chr_mark']
    return L


def tr0(u, i, st):
    a, op, m = i.a, i.op, i.mode
    live, lo = u.live_in[a], u.live_out[a]
    wrap = bool(live & C_)
    absr = m in ('abs', 'abx', 'aby', 'zp', 'zpx', 'zpy')
    # ---- special hardware reads
    hwsrc = None
    if absr and m == 'abs' and i.arg in HW_READ and op in ('LDA', 'CMP', 'AND', 'ORA', 'EOR', 'ADC', 'SBC'):
        if op == 'LDA': return HW_READ[i.arg] + setnz(u, 'a', a)
        hwsrc = ['ld ixl,a'] + HW_READ[i.arg] + ['ld ixh,a', 'ld a,ixl']       # value in IXH, A restored
    elif absr and m == 'abs' and i.arg in HW_READ:
        raise SystemExit('hardware read %04X by %s at %04X' % (i.arg, op, a))
    if op == 'LDA':
        if m == 'imm': return ['ld a,0x%02X' % i.arg] + setnz(u, 'a', a)
        if m in ('zp', 'abs'): return ['ld a,(%s)' % u.ref(i.arg)] + setnz(u, 'a', a)
        return hl_for(u, i, wrap, st) + ['ld a,(hl)'] + setnz(u, 'a', a)
    if op == 'STA':
        if m in ('zp', 'abs'): return ['ld (%s),a' % u.ref(i.arg)]
        return hl_for(u, i, wrap, st) + ['ld (hl),a']
    if op in ('LDX', 'LDY'):
        r = 'c' if op == 'LDX' else 'e'
        if m == 'imm': return ['ld %s,0x%02X' % (r, i.arg)] + setnz(u, r, a)
        return hl_for(u, i, wrap, st) + ['ld %s,(hl)' % r] + setnz(u, r, a)
    if op in ('STX', 'STY'):
        r = 'c' if op == 'STX' else 'e'
        if m in ('zp', 'abs'): return ['ld a,%s' % r, 'ld (%s),a' % u.ref(i.arg)] if False else hl_for(u, i, wrap, st) + ['ld (hl),%s' % r]
        return hl_for(u, i, wrap, st) + ['ld (hl),%s' % r]
    if op in ('TAX', 'TAY', 'TXA', 'TYA'):
        d, s = {'TAX': ('c', 'a'), 'TAY': ('e', 'a'), 'TXA': ('a', 'c'), 'TYA': ('a', 'e')}[op]
        return ['ld %s,%s' % (d, s)] + setnz(u, d, a)
    if op in ('INX', 'DEX', 'INY', 'DEY'):
        return [{'INX': 'inc c', 'DEX': 'dec c', 'INY': 'inc e', 'DEY': 'dec e'}[op]]
    if op in ('INC', 'DEC'):
        return hl_for(u, i, wrap, st) + ['%s (hl)' % op.lower()]
    if op in ('ASL', 'LSR', 'ROL', 'ROR'):
        z = {'ASL': ('add a,a', 'sla (hl)'), 'LSR': ('srl a', 'srl (hl)'), 'ROL': ('rl a', 'rl (hl)'), 'ROR': ('rr a', 'rr (hl)')}[op]
        if m == 'acc': return [z[0]]
        return hl_for(u, i, wrap, st) + [z[1]]
    if op == 'CLC':
        n = u.nxt(a)
        if n in u.code and not isinstance(u.code[n], tuple) and u.code[n].op == 'ADC' and n not in u.targets: return []
        return ['or a'] if not lo & (N_ | Z_) else ['scf', 'ccf']
    if op == 'SEC':
        n = u.nxt(a)
        if n in u.code and not isinstance(u.code[n], tuple) and u.code[n].op == 'SBC' and n not in u.targets: return []
        return ['scf']
    if op in ('CLD', 'SED'): return []
    if op in ('ADC', 'SBC', 'CMP', 'AND', 'ORA', 'EOR'):
        L = []
        if m == 'imm': src = '0x%02X' % i.arg
        elif hwsrc: L, src = list(hwsrc), 'ixh'
        else:
            L = hl_for(u, i, wrap, st)
            src = '(hl)'
        if op == 'ADC':
            return L + [('add a,%s' if st['prev'].get(a) == 'CLC' else 'adc a,%s') % src]
        if op == 'SBC':
            ps = st['prev'].get(a) == 'SEC'
            if not ps: L.append('ccf')
            L.append(('sub %s' if ps else 'sbc a,%s') % src)
            if lo & C_:
                ch = fuse_ok(u, a)
                if ch: st['invert'].update(c for c in ch if u.code[c].op in ('BCC', 'BCS'))
                else: L.append('ccf')
            return L
        if op == 'CMP':
            L.append('cp %s' % src)
            if lo & C_:
                ch = fuse_ok(u, a)
                if ch: st['invert'].update(c for c in ch if u.code[c].op in ('BCC', 'BCS'))
                else: L.append('ccf')
            return L
        z80 = {'AND': 'and', 'ORA': 'or', 'EOR': 'xor'}[op]
        if lo & C_:
            return L + ['push af', '%s %s' % (z80, src), 'ld ixl,a', 'pop af', 'ld a,ixl'] + (['inc a', 'dec a'] if lo & (N_ | Z_) else [])
        return L + ['%s %s' % (z80, src)]
    if op in ('CPX', 'CPY'):
        r = 'c' if op == 'CPX' else 'e'
        L = []
        if m == 'imm': src = '0x%02X' % i.arg
        else:
            L = hl_for(u, i, wrap, st)
            src = '(hl)'
        L += ['ld ixl,a', 'ld a,%s' % r, 'cp %s' % src, 'ld a,ixl']
        if lo & C_:
            ch = fuse_ok(u, a)
            if ch: st['invert'].update(c for c in ch if u.code[c].op in ('BCC', 'BCS'))
            else: L.append('ccf')
        return L
    if op in ('BEQ', 'BNE', 'BPL', 'BMI', 'BCC', 'BCS'):
        cc = {'BEQ': 'z', 'BNE': 'nz', 'BPL': 'p', 'BMI': 'm', 'BCC': 'nc', 'BCS': 'c'}[op]
        if a in st['invert']: cc = {'nc': 'c', 'c': 'nc'}[cc]
        return ['jp %s,%s' % (cc, lname(u, i.tgt))]
    if op in ('JMP', 'JSR'):
        j = 'jp' if op == 'JMP' else 'call'
        if i.tgt in EXT: return ['%s %s' % (j, EXT[i.tgt])]
        if i.tgt in REPLACED: return ['%s %s' % (j, REPLACED[i.tgt])]
        if i.tgt not in u.code and u.lo >= MOD_START and ENGINE_START <= i.tgt < ENGINE_END: return ['%s l_%04X' % (j, i.tgt)]
        return ['%s %s' % (j, lname(u, i.tgt))]
    if op == 'RTS': return ['ret']
    if op == 'PHA': return ['push af']
    if op == 'PLA':
        n2 = a + 1
        if n2 in u.code and not isinstance(u.code[n2], tuple) and u.code[n2].op == 'PLA' and n2 not in u.targets:
            return ['pop hl            ; PLA;PLA = discard the return address (non-local exit): one Z80 word']
        p = a - 1
        if p in u.code and not isinstance(u.code[p], tuple) and u.code[p].op == 'PLA' and a not in u.targets and st['dblpla'].get(p):
            return []
        return ['pop hl', 'ld a,h'] + setnz(u, 'a', a)
    if op == 'NOP': return ['nop']
    raise SystemExit('cannot translate %s at %04X' % (op, a))


def fmt(v):
    if v.mode == 'rel': return '%s $%04X' % (v.op, v.tgt)
    if v.mode == 'imp': return v.op
    if v.mode == 'acc': return v.op + ' A'
    return '%s %s' % (v.op, FMT[v.mode].format(v.arg))


def translate(u):
    out = []
    st = {'hlc': None, 'invert': set(), 'prev': {}, 'dblpla': {}}
    for a in u.order:
        v = u.code[a]
        if not isinstance(v, tuple) and v.op == 'PLA' and a + 1 in u.code and not isinstance(u.code[a + 1], tuple) and u.code[a + 1].op == 'PLA' and a + 1 not in u.targets: st['dblpla'][a] = True
    prev = None
    for a in u.order:
        v = u.code[a]
        if isinstance(v, tuple): prev = None; continue
        if prev is not None and a not in u.targets and prev.op in ('CLC', 'SEC') and prev.a + prev.size == a: st['prev'][a] = prev.op
        prev = v
    RE_CLOB = re.compile(r'\bhl\b|\bh\b|\bl\b|^call|^jp|^jr|^ret')
    for a in u.order:
        v = u.code[a]
        if a in u.targets:
            out.append('%s:%s' % (lname(u, a), ('   ; ' + LAB[a]) if a in LAB else ''))
            st['hlc'] = None
        if isinstance(v, tuple):
            st['hlc'] = None
            out.append('        ; %04X patched' % a)
            out += [l[1:] if l.startswith('@') else '        ' + l for l in v[1]]      # '@' = a label line (column 0)
            continue
        z = tr(u, v, st)
        if v.op in ('JSR', 'RTS', 'JMP', 'PLA', 'PHA') or (v.mode != 'izy' and any(RE_CLOB.search(x) for x in z)): st['hlc'] = None
        if st['hlc'] and (v.op in ('LDY', 'TAY', 'INY', 'DEY') or any(re.match(r'(inc|dec) e$|ld e,', x) for x in z)): st['hlc'] = None
        if st['hlc'] and v.mode in ('zp', 'abs') and v.op in ('STA', 'STX', 'STY', 'INC', 'DEC', 'ASL', 'LSR', 'ROL', 'ROR') and v.arg in (st['hlc'][1], st['hlc'][1] + 1): st['hlc'] = None
        out.append('i%s%04X:   ; %-9s %s' % (u.px, a, ' '.join('%02X' % b for b in v.b), fmt(v)))
        out += ['        ' + l for l in z]
    return out


RAM_FIXED = [('ZP', 0xC000, 0x100), ('VIC', 0xC100, 0x40), ('SID', 0xC140, 0x20), ('CIA', 0xC160, 0x10), ('SYS1', 0xC170, 0x28), ('SYS2', 0xC198, 4),
             ('LD0', 0xC19C, 0x10), ('LD1', 0xC1AC, 0x10), ('MUS', 0xC200, 0x100), ('PV', 0xC300, 0x100), ('SCR', 0xC400, 0x400), ('COL', 0xC800, 0x400),
             ('VARB', 0xCC00, 0x200), ('LVP', 0xCE00, 0x400), ('CHR', 0xD200, 0x800)]
EMB_BASE = 0xDA00


def gen_memmap():
    L = ['; Generated by tools/t6502/tz80.py: RAM blocks of the translated code (page 3)']
    for n, a, sz in RAM_FIXED:
        L.append('%-5s equ 0x%04X      ; size 0x%X' % (n, a, sz))
    b = EMB_BASE
    for k, (s0, e0) in enumerate(EMB):
        L.append('EMB%-3d equ 0x%04X      ; C64 %04X-%04X' % (k, b, s0, e0))
        b += e0 - s0
    L.append('EMB_END equ 0x%04X' % b)
    return L


def gen_maptab():
    """slow-path rows for `mapp`: (c64 start, c64 end, delta) with Z80 address = c64 address + delta (16 bit wrap); terminated by 0,0,0.
    The page-granular regions (SCR COL VARB LVP CHR) are handled by the 256-entry MAPD table; these rows cover what is not page aligned."""
    L = ['; slow-path pointer mapping rows (start, end, delta); the first row maps the level file data ($7530-$7CFF: screen codes, color dump) onto FBUF', 'maptab:',
         '        dw 0x7530,0x7D00,FBUF-0x7530   ; the loader decompresses the level here (shared 2 KB buffer, see plat_equ.inc)']
    for k, (s0, e0) in enumerate(EMB):
        L.append('        dw 0x%04X,0x%04X,EMB%d-0x%04X' % (s0, e0, k, s0))
    L.append('        dw 0,0,0')
    return L


def gen_mapd():
    """256-entry table indexed by the high byte of a C64 address: 0 = identity (ROM image), 0xFF = slow rows, 0xFE = lazily loaded file page, else Z80 high byte - C64 high byte"""
    t = [0] * 256
    for (s0, e0), base in ((SCR, 0xC400), (COL, 0xC800), (VARB, 0xCC00), (LVP, 0xCE00), (CHR, 0xD200)):
        for h in range(s0 >> 8, (e0 + 0xFF) >> 8):
            t[h] = ((base >> 8) - (s0 >> 8)) & 0xFF
    # SCR/COL sizes are 0x400 = 4 pages; the C64 ranges above already are page aligned
    for s0, e0 in EMB:
        for h in range(s0 >> 8, (e0 - 1) >> 8 + 1 if False else ((e0 - 1) >> 8) + 1):
            t[h] = 0xFF
    for h in range(0x75, 0x7D):
        t[h] = 0xFF
    for h in list(range(0x90, 0x98)) + list(range(0xC6, 0xCE)) + list(range(0x09, 0x0C)) + list(range(0x17, 0x20)):
        t[h] = 0xFE
    L = ['; Generated by tz80.py: MAPD (256 bytes, assembled at 0x7F00): per C64 high byte']
    for r in range(0, 256, 16):
        L.append('        db ' + ','.join('0x%02X' % t[r + k] for k in range(16)))
    return L


def gen_embinit():
    L = ['; initial values of the EMB cells come from the C64 image in ROM (same addresses): c64 start, length, RAM destination', 'embinit:']
    for k, (s0, e0) in enumerate(EMB):
        L.append('        dw 0x%04X,0x%04X,EMB%d' % (s0, e0 - s0, k))
    L.append('        dw 0,0,0')
    return L


def unit_map(u):
    def is_pair(a):
        v = u.code[a]
        if isinstance(v, tuple) or v.op != 'PLA': return False
        nx, pv = u.code.get(a + 1), u.code.get(a - 1)
        if nx and not isinstance(nx, tuple) and nx.op == 'PLA' and a + 1 not in u.targets: return True
        return bool(pv and not isinstance(pv, tuple) and pv.op == 'PLA' and a not in u.targets)
    return {'%04X' % a: {'live': u.live_in[a], 'op': (u.code[a].op if not isinstance(u.code[a], tuple) else 'PATCH'), 'pair': is_pair(a)} for a in u.order}


def main():
    import json
    maps = {}
    eng = Unit('engine', mem, ENG_ROOTS, ENGINE_START, ENGINE_END, 'l_')

    def build_mods(eng_unit, hook_after=None):
        out_ = {}
        for L in LEVELS:
            m = image(L)
            roots = sorted({m[a + 1] | m[a + 2] << 8 for a in HOOK_SLOTS if m[a] == 0x4C})
            er = collections.defaultdict(int)
            for a in HOOK_SLOTS:
                if m[a] == 0x4C and hook_after: er[m[a + 1] | m[a + 2] << 8] |= hook_after.get(a, 0)    # flags the engine reads after the hook returns
            out_[L] = (m, roots, Unit('level ' + L, m, roots, 0x7D66, MOD_END, 'm%s_' % L, ext=eng_unit, extra_ret=dict(er)))
        return out_

    def pass_info(mods_, eng_unit):
        extra_ = collections.defaultdict(int)       # engine entry -> flags hook code needs back after calling it
        for L, (m, roots, mu) in mods_.items():
            for a in mu.order:
                v = mu.code[a]
                if not isinstance(v, tuple) and v.op == 'JSR' and v.tgt not in mu.code and ENGINE_START <= v.tgt < ENGINE_END and a + 3 in mu.live_in:
                    extra_[v.tgt] |= mu.live_in[a + 3]
        hook_live_ = collections.defaultdict(int)   # hook slot -> flags read at the entry of any level's hook code
        for L, (m, roots, mu) in mods_.items():
            for a in HOOK_SLOTS:
                if m[a] == 0x4C:
                    hook_live_[a] |= mu.live_in.get(m[a + 1] | m[a + 2] << 8, 0)
        return dict(extra_), dict(hook_live_)

    mods0 = build_mods(eng)
    extra, hook_live = pass_info(mods0, eng)
    for _it in range(5):                            # flags live AFTER a hook call must also be exact BEFORE it (a hook may be a bare RTS): iterate to a fixpoint
        eng = Unit('engine', mem, ENG_ROOTS, ENGINE_START, ENGINE_END, 'l_', extra_ret=extra, hook_live=hook_live)
        hook_after = {}
        for a in eng.order:
            v = eng.code[a]
            if not isinstance(v, tuple) and v.op == 'JSR' and v.tgt in HOOK_SLOTS and a + 3 in eng.live_in:
                hook_after[v.tgt] = hook_after.get(v.tgt, 0) | eng.live_in[a + 3]
        new_live = {k: hook_live.get(k, 0) | hook_after.get(k, 0) for k in set(hook_live) | set(hook_after)}
        if new_live == hook_live: break
        hook_live = new_live
    MODS = build_mods(eng, hook_after)
    maps['engine'] = unit_map(eng)
    rep = ['engine: %d instructions, %d code bytes' % (len(eng.code), sum(v.size for v in eng.code.values() if not isinstance(v, tuple)))]
    rep += ['  problem: ' + p for p in eng.problems]
    out = ['; Generated by tools/t6502/tz80.py from the Space Taxi engine - do not edit by hand.',
           '; A=A X=C (B=0) Y=E (D=0), carry = carry, HL IXL AF\' scratch; see tz80.py for the memory model.', '']
    out += translate(eng)
    out += ['']
    lv = ['; Generated by tools/t6502/tz80.py: level hook modules (the code of TAXI_MOD_x from the hook slots $7D66.., Z80)', '']
    tot = 0
    for L in LEVELS:
        m, roots, mu = MODS[L]
        maps['module' + L] = unit_map(mu)
        rep += ['  level %s: %d instructions %d bytes  %s' % (L, len(mu.code), sum(v.size for v in mu.code.values() if not isinstance(v, tuple)), '; '.join(mu.problems))]
        tot += sum(v.size for v in mu.code.values() if not isinstance(v, tuple))
        lv.append('; ---------------- level %s' % L)
        lv.append('lvl_%s_hooks:   ; hook slot entry points (6502 slots 7D66 7D69 7D6C 7D6F 7D72 7D75)' % L)
        for a in HOOK_SLOTS:
            tg = m[a + 1] | m[a + 2] << 8 if m[a] == 0x4C else None
            lv.append('        dw %s' % (('m%s_%04X' % (L, tg)) if tg is not None else '0'))
        lv += translate(mu)
    json.dump(maps, open(os.path.join(ROOT, 'docs', 'tz_map.json'), 'w'))
    rep.append('hook modules total 6502 code bytes: %d' % tot)
    open(os.path.join(ROOT, 'src', 'levels.asm'), 'w').write(chr(10).join(lv) + chr(10))
    os.makedirs(os.path.join(ROOT, 'src'), exist_ok=True)
    open(os.path.join(ROOT, 'src', 'game.asm'), 'w').write('\n'.join(out) + '\n')
    for fn, lines_ in (('memmap.inc', gen_memmap()), ('maptab.inc', gen_maptab()), ('embinit.inc', gen_embinit()), ('mapd.inc', gen_mapd())):
        open(os.path.join(ROOT, 'src', fn), 'w').write(chr(10).join(lines_) + chr(10))
    open(os.path.join(ROOT, 'docs', 'tz_report.txt'), 'w').write('\n'.join(rep) + '\n')
    print('\n'.join(rep))
    print('z80 lines', len(out))


if __name__ == '__main__':
    main()
