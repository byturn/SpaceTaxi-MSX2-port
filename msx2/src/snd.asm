; Space Taxi MSX2 - sound bank (bank 10, assembled at 8000h).
; The C64 engine writes the SID registers into the shadow block SID ($C140).  snd_update (called by the ISR once per vblank, bank 10 mapped into page 2)
; turns the three SID voices into the three PSG channels: gate -> software ADSR envelope -> PSG volume, frequency register -> tone period,
; noise waveform -> PSG noise.  The filter, pulse width and the waveforms other than noise (all square on the PSG) are ignored.
        DEVICE NOSLOT64K
        include "plat_equ.inc"
        include "core_syms.inc"

        org 0x8000
        jp snd_init                     ; +0
        jp snd_update                   ; +3

SNDV    equ 0xF280                      ; 3 voices x 8 bytes: +0 level, +1 state (0 idle 1 attack 2 decay 3 sustain 4 release), +2 gate, +3,4 last SID frequency, +5,6 its period
snd_mix equ SNDV + 24                   ; PSG mixer under construction
snd_np  equ SNDV + 25                   ; noise period of the last noise voice (0 = none)
snd_v   equ SNDV + 26                   ; current voice
snd_mv  equ SNDV + 27                   ; master volume

PSG_A   equ 0xA0
PSG_D   equ 0xA1

snd_init:
        ld hl,SNDV
        ld de,SNDV + 1
        ld bc,27
        ld (hl),0
        ldir
        ld c,0
.s:     ld a,c
        out (PSG_A),a
        xor a
        out (PSG_D),a
        inc c
        ld a,c
        cp 7
        jr nz,.s
        ld a,7                          ; mixer: everything off, port A input / port B output as the BIOS leaves it
        out (PSG_A),a
        ld a,0xBF
        out (PSG_D),a
        ld a,8
        out (PSG_A),a
        xor a
        out (PSG_D),a
        ld a,9
        out (PSG_A),a
        xor a
        out (PSG_D),a
        ld a,10
        out (PSG_A),a
        xor a
        out (PSG_D),a
        ret

snd_update:
        push ix
        push iy
        ld a,(SID + 24)
        and 15
        ld (snd_mv),a
        ld a,0x3F                       ; all tones and noises off
        ld (snd_mix),a
        xor a
        ld (snd_np),a
        ld (snd_v),a
        ld ix,SNDV
        ld iy,SID
.v:     ld a,(iy+4)                     ; control register: gate edge starts attack / release
        and 1
        ld c,a
        ld a,(ix+2)
        cp c
        jr z,.ng
        ld (ix+2),c
        ld a,c
        or a
        ld a,4
        jr z,.sst
        ld a,1
.sst:   ld (ix+1),a
.ng:    ld a,(ix+1)                     ; envelope
        or a
        jp z,.out
        cp 1
        jr z,.att
        cp 2
        jr z,.dec
        cp 3
        jr z,.sus
        ld a,(iy+6)                     ; release
        and 15
        ld hl,dec_tab
        add a,l
        ld l,a
        ld b,(hl)
        ld a,(ix+0)
        sub b
        jr nc,.rl
        xor a
        ld (ix+1),a
.rl:    ld (ix+0),a
        jr .out
.att:   ld a,(iy+5)
        rrca
        rrca
        rrca
        rrca
        and 15
        ld hl,atk_tab
        add a,l
        ld l,a
        ld a,(hl)
        add a,(ix+0)
        jr nc,.ak
        ld a,255
.ak:    ld (ix+0),a
        cp 255
        jr nz,.out
        ld (ix+1),2
        jr .out
.dec:   ld a,(iy+6)                     ; sustain level = n * 17
        and 0xF0
        ld b,a
        rrca
        rrca
        rrca
        rrca
        or b
        ld e,a
        ld a,(iy+5)
        and 15
        ld hl,dec_tab
        add a,l
        ld l,a
        ld b,(hl)
        ld a,(ix+0)
        sub b
        jr c,.dr
        cp e
        jr nc,.dk
.dr:    ld a,e
        ld (ix+1),3
.dk:    ld (ix+0),a
        jr .out
.sus:   ld a,(iy+6)
        and 0xF0
        ld b,a
        rrca
        rrca
        rrca
        rrca
        or b
        ld (ix+0),a
.out:   ld a,(ix+0)                     ; volume = (level / 16) * master / 15
        rrca
        rrca
        rrca
        rrca
        and 15
        ld b,a
        ld a,(snd_mv)
        ld c,a
        xor a
        ld e,b
        ld d,0
        ld l,0
        ld h,0
        ld a,c
        or a
        jr z,.pz
.mu:    add hl,de                       ; HL = level4 * master
        dec c
        jr nz,.mu
.pz:    ld a,l                          ; (prod + prod / 16 + 1) / 16
        ld c,a
        ld a,l
        rrca
        rrca
        rrca
        rrca
        and 15
        add a,c
        inc a
        rrca
        rrca
        rrca
        rrca
        and 15
        ld b,a                          ; B = PSG volume 0..15
        ld a,(ix+1)
        or a
        jr nz,.sound
        ld b,0
.sound: ld a,(iy+4)
        and 0x80
        jr nz,.noise
        ld l,(iy+0)                     ; tone: period = 1905600 / frequency register
        ld h,(iy+1)
        ld a,h
        or l
        jr nz,.hz
        ld b,0
        jr .write
.hz:    ld a,l
        cp (ix+3)
        jr nz,.nd
        ld a,h
        cp (ix+4)
        jr z,.cached
.nd:    ld (ix+3),l
        ld (ix+4),h
        call divk
        ld (ix+5),l
        ld (ix+6),h
.cached:ld l,(ix+5)
        ld h,(ix+6)
        ld a,b
        or a
        jr z,.write
        ld a,(snd_v)                    ; enable the tone of this voice
        ld c,a
        ld a,1
        inc c
.sh1:   dec c
        jr z,.sh2
        add a,a
        jr .sh1
.sh2:   cpl
        ld c,a
        ld a,(snd_mix)
        and c
        ld (snd_mix),a
        jr .write
.noise: ld a,b
        or a
        jr z,.write
        ld l,(iy+0)
        ld h,(iy+1)
        ld a,h
        or l
        jr z,.write
        call divk
        add hl,hl                       ; noise period = period / 64, 1..31
        add hl,hl
        ld a,h
        cp 32
        jr c,.n1
        ld a,31
.n1:    or a
        jr nz,.n2
        inc a
.n2:    ld (snd_np),a
        ld a,(snd_v)                    ; enable the noise of this voice (bit v + 3)
        ld c,a
        ld a,8
        inc c
.sh3:   dec c
        jr z,.sh4
        add a,a
        jr .sh3
.sh4:   cpl
        ld c,a
        ld a,(snd_mix)
        and c
        ld (snd_mix),a
        ld hl,0
.write: ld a,(snd_v)                    ; PSG: period (R 2v, 2v+1) and volume (R 8+v)
        add a,a
        out (PSG_A),a
        ld a,l
        out (PSG_D),a
        ld a,(snd_v)
        add a,a
        inc a
        out (PSG_A),a
        ld a,h
        and 15
        out (PSG_D),a
        ld a,(snd_v)
        add a,8
        out (PSG_A),a
        ld a,b
        out (PSG_D),a
        ld de,8                         ; SNDV voices are 8 bytes apart, SID voices 7
        add ix,de
        ld de,7
        add iy,de
        ld a,(snd_v)
        inc a
        ld (snd_v),a
        cp 3
        jp nz,.v
        ld a,(snd_np)
        or a
        jr z,.mix
        ld b,a
        ld a,6
        out (PSG_A),a
        ld a,b
        out (PSG_D),a
.mix:   ld a,7
        out (PSG_A),a
        ld a,(snd_mix)
        or 0x80
        out (PSG_D),a
        pop iy
        pop ix
        ret

; divk: HL = 1905600 / HL (clamped to 1..4095, HL is never 0)
divk:   push ix
        push bc
        ld b,h
        ld c,l
        ld hl,0
        ld de,0x1A40
        ld a,0x1D
        ld ixh,24
.dl:    sla e
        rl d
        rla
        adc hl,hl
        or a
        sbc hl,bc
        jr nc,.ok
        add hl,bc
        jr .nx
.ok:    inc e
.nx:    dec ixh
        jr nz,.dl
        or a                            ; quotient in A:D:E
        jr nz,.big
        ld a,d
        cp 0x10
        jr nc,.big
        ld h,d
        ld l,e
        ld a,h
        or l
        jr nz,.fin
        inc l
        jr .fin
.big:   ld hl,4095
.fin:   pop bc
        pop ix
        ret

        ALIGN 16
atk_tab:                                ; level increase per frame (60 Hz) for the SID attack times 2 8 16 24 38 56 68 80 100 250 500 800 1000 3000 5000 8000 ms
        db 255,255,255,177,112,76,62,53,42,17,9,5,4,2,1,1
dec_tab:                                ; level decrease per frame for decay / release times 6 24 48 72 114 168 204 240 300 750 1500 2400 3000 9000 15000 24000 ms
        db 255,177,88,59,37,25,21,18,14,6,3,2,1,1,1,1

        ASSERT $ <= 0xC000
        SAVEBIN "../build/snd.bin", 0x8000, 0x4000
