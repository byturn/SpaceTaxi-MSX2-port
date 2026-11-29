; Space Taxi MSX2 - BGM on the OPLL (YM2413, MSX-MUSIC / FM-PAC), bank 11 (assembled at 8000h).
; The songs are OPLL register writes at the 50 Hz tick of the C64 (tools/opll_music.py): records (dt, register, value), 255 = end.  The sound bank (snd.asm,
; bank 10) calls these routines through a small RAM trampoline (page 2 holds bank 10 while it runs): +0 init (detect the OPLL at boot), +3 play (A = song), +6 one tick,
; +9 stop.  Without an OPLL snd.asm keeps playing the songs on the PSG.
        DEVICE NOSLOT64K
        include "plat_equ.inc"
        include "core_syms.inc"

        org 0x8000
        jp opll_init                    ; +0
        jp opll_play                    ; +3
        jp opll_step                    ; +6
        jp opll_stop                    ; +9

OPLL_A  equ 0x7C
OPLL_D  equ 0x7D
RDSLT   equ 0x000C
WRSLT   equ 0x0014
EXPTBL  equ 0xFCC1
; ---- detection: the MSX-MUSIC BIOS ROM (internal OPLL: "APRLOPLL" at 4018h) or an FM-PAC ("PAC2OPLL" at 4018h) in any slot
opll_init:
        xor a
        ld (opll_on),a
        ld b,0                          ; primary slot
.p:     ld hl,EXPTBL
        ld e,b
        ld d,0
        add hl,de
        ld a,(hl)
        and 0x80
        jr nz,.exp
        ld a,b
        call .test
        jr z,.found
        jr .nx
.exp:   ld c,0                          ; secondary slot
.s:     ld a,c
        add a,a
        add a,a
        or b
        or 0x80
        call .test
        jr z,.found
        inc c
        ld a,c
        cp 4
        jr nz,.s
.nx:    inc b
        ld a,b
        cp 4
        jr nz,.p
        ret
.found: ld a,(opll_pac)
        or a
        jr z,.go                        ; internal OPLL: its I/O ports are always there
        ld a,(opll_try)                 ; FM-PAC: bit 0 of 7FF6h enables the I/O ports 7Ch / 7Dh
        ld hl,0x7FF6
        ld e,1
        call WRSLT
.go:    ld a,1
        ld (opll_on),a
        jp opll_reset

; .test: A = slot -> Z when an OPLL signature is at 4018h (opll_pac = 1 for an FM-PAC, opll_try = the slot).  Keeps B, C.
.test:  push bc
        ld (opll_try),a
        ld hl,sig_int
        call .cmp
        jr z,.yi
        ld hl,sig_pac
        call .cmp
        jr nz,.no
        ld a,1
        jr .yp
.yi:    xor a
.yp:    ld (opll_pac),a
        xor a                           ; Z
        pop bc
        ret
.no:    or 1                            ; NZ
        pop bc
        ret
.cmp:   ld de,0x4018                    ; compare 8 bytes of the slot (RDSLT destroys the registers: everything is on the stack)
        ld b,8
.cl:    push bc
        push hl
        push de
        ld a,(opll_try)
        ex de,hl
        call RDSLT
        pop de
        pop hl
        pop bc
        cp (hl)
        ret nz
        inc hl
        inc de
        djnz .cl
        ret

sig_int: db "APRLOPLL"
sig_pac: db "PAC2OPLL"

; ---- OPLL register write: B = register, C = value (HL, DE kept)
opll_w: ld a,b
        out (OPLL_A),a
        nop
        nop
        nop
        ld a,c
        out (OPLL_D),a
        ld b,6                          ; ~ 24 us: the chip needs 84 clocks after a data write
.d:     djnz .d
        ret

opll_reset:                             ; rhythm mode off, all channels key off and silent
        ld b,0x0E
        ld c,0
        call opll_w
        xor a
.l:     push af
        add a,0x20
        ld b,a
        ld c,0
        call opll_w
        pop af
        push af
        add a,0x30
        ld b,a
        ld c,0x0F
        call opll_w
        pop af
        inc a
        cp 9
        jr nz,.l
        ret

opll_stop:
        jp opll_reset

opll_play:                              ; the song is snd_song (0..7)
        ld a,(snd_song)
        and 7
        add a,a
        ld l,a
        ld h,0
        ld de,opll_song_tab
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        ex de,hl                        ; HL = stream
        ld (opll_ptr),hl
        ld a,(hl)                       ; dt of the first record
        ld (opll_cnt),a
        call opll_reset
        ld a,1
        ld (snd_playing),a
        ld a,(opll_cnt)
        or a
        ret nz                          ; (a first record at tick 0 is played by the first tick: dt 0 fires at once)
        jp opll_fire

opll_step:                              ; one 50 Hz tick
        ld a,(opll_cnt)
        or a
        jr z,opll_fire
        dec a
        ld (opll_cnt),a
        ret
opll_fire:
        ld hl,(opll_ptr)
        ld a,(hl)                       ; dt (already waited for)
        inc hl
        ld b,(hl)                       ; register
        inc hl
        ld c,(hl)                       ; value
        inc hl
        ld a,b
        cp 0xFF
        jr z,.end
        cp 0x1E
        jr z,.nop
        push hl
        call opll_w
        pop hl
.nop:   ld (opll_ptr),hl
        ld a,(hl)                       ; dt of the next record
        ld (opll_cnt),a
        or a
        jr z,opll_fire
        ret
.end:   xor a
        ld (snd_playing),a
        jp opll_reset

        include "opllmusic.inc"
        ASSERT $ <= 0xC000
        SAVEBIN "../build/opll.bin", 0x8000, 0x4000
