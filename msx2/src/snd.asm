; Space Taxi MSX2 - sound bank (bank 10, assembled at 8000h).
; The C64 engine writes the SID registers into the shadow block SID ($C140).  snd_update (called by the ISR once per vblank, bank 10 mapped into page 2)
; turns the three SID voices into the three PSG channels: gate -> software ADSR envelope -> PSG volume, frequency register -> tone period,
; noise waveform -> PSG noise.  The filter, pulse width and the waveforms other than noise (all square on the PSG) are ignored.
        DEVICE NOSLOT64K
        include "plat_equ.inc"
        include "core_syms.inc"

        org 0x8000
        jp snd_init                     ; +0
        jp snd_tick                     ; +3  once per frame sync of the engine: music events, then the SID shadow -> PSG
        jp snd_play                     ; +6  song number in snd_song
        jp snd_stop                     ; +9
        jp pal_step                     ; +12 the rainbow palette step of ELECTROIDS (called by the ISR)
        jp speak_word                  ; +15 word code in snd_song

SNDV    equ 0xF280                      ; 3 voices x 8 bytes: +0 level, +1 state (0 idle 1 attack 2 decay 3 sustain 4 release), +2 gate, +3,4 last SID frequency, +5,6 its period
snd_mix equ SNDV + 24                   ; PSG mixer under construction
snd_np  equ SNDV + 25                   ; noise period of the last noise voice (0 = none)
snd_v   equ SNDV + 26                   ; current voice
snd_mv  equ SNDV + 27                   ; master volume
mus_ptr equ SNDV + 28                   ; word: next event record of the song
mus_cnt equ SNDV + 30                   ; ticks until it
mus_acc equ SNDV + 31                   ; 50 Hz tick generator on 60 Hz machines

PSG_A   equ 0xA0
PSG_D   equ 0xA1

snd_init:
        ld hl,SNDV
        ld de,SNDV + 1
        ld bc,27
        ld (hl),0
        ldir
        xor a
        ld (snd_playing),a
        ld (snd_song),a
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
        ; ---- the SCC of the KonamiSCC mapper: 3Fh in the bank register of the window 8000h-9FFFh shows its registers at 9800h.  A routine in RAM does that (this code runs in that window)
        ld hl,scc_probe_src
        ld de,scc_code
        ld bc,scc_probe_end - scc_probe_src
        ldir
        xor a
        ld (scc_prev),a
        ld (scc_act),a
        ld a,0xFF
        ld (scc_wch),a
        ld (scc_cur),a
        ld (scc_cur + 1),a
        ld (scc_cur + 2),a
        call scc_code                   ; A = 1 when the wave RAM answers (a plain Konami mapper has no SCC)
        ld (scc_ok),a
        ld hl,scc_flush_src             ; the flush replaces the probe
        ld de,scc_code
        ld bc,scc_flush_end - scc_flush_src
        ldir
        ret

; the probe (assembled for its place in RAM): the wave RAM at 9800h must read back what is written
scc_probe_src:
        DISP scc_code
        ld a,0x3F
        ld (BANK_REG_8),a
        ld a,0x40
        ld (0x9800),a
        ld a,(0x9800)
        cp 0x40
        jr nz,.bad
        ld a,0xC0
        ld (0x9800),a
        ld a,(0x9800)
        cp 0xC0
        jr nz,.bad
        ld a,7                          ; channels 1..3 on
        ld (0x988F),a
        ld e,1
        jr .done
.bad:   ld e,0
.done:  ld a,2 * BANK_SND               ; this bank back into the window
        ld (BANK_REG_8),a
        ld a,e
        ret
        ENT
scc_probe_end:

; the flush (assembled for its place in RAM): the SCC registers into the window, the waveform (if one is pending), the frequencies and volumes of the channels 1..3, the sound bank back
scc_flush_src:
        DISP scc_code
        ld a,i
        push af
        di
        ld a,0x3F
        ld (BANK_REG_8),a
        ld a,(scc_wch)
        cp 0xFF
        jr z,.nw
        rrca
        rrca
        rrca
        and 0xE0
        ld e,a
        ld d,0x98
        ld hl,scc_wave
        ld bc,32
        ldir
        ld a,0xFF
        ld (scc_wch),a
.nw:    ld hl,scc_fr
        ld de,0x9880
        ld bc,6
        ldir
        ld de,0x988A                    ; (HL = scc_vol)
        ld bc,3
        ldir
        ld a,2 * BANK_SND
        ld (BANK_REG_8),a
        pop af
        ret po
        ei
        ret
        ENT
scc_flush_end:

; scc_voice: a tone voice of a song goes to the SCC.  HL = PSG tone period (SCC period = HL - 1: the same divider), IX = voice state, IY = SID registers of the voice, snd_v = voice.
; The volume is linear (the envelope level * master volume / 15), the waveform follows the SID control register.  Keeps HL.
scc_voice:
        push hl
        ld d,h
        ld e,l                          ; DE = period
        ld a,(ix+1)                     ; envelope idle: silent
        or a
        jr z,.nv
        ld a,(ix+0)
        rrca
        rrca
        rrca
        rrca
        and 15
        jr z,.nv
        ld b,a                          ; level / 16
        ld a,(snd_mv)
        inc a
        push de
        ld e,a
        ld d,0
        ld hl,0
.m:     add hl,de
        djnz .m
        pop de
        ld a,l                          ; (level / 16) * (master + 1) / 16
        rrca
        rrca
        rrca
        rrca
        and 15
        ld c,a
        ld a,(snd_v)
        push de
        ld e,a
        ld d,0
        ld hl,scc_vol
        add hl,de
        pop de
        ld (hl),c
.nv:    dec de                          ; period - 1
        ld a,(snd_v)
        add a,a
        push de
        ld e,a
        ld d,0
        ld hl,scc_fr
        add hl,de
        pop de
        ld (hl),e
        inc hl
        ld (hl),d
        ; waveform: pulse (bit 6) with the width class, + triangle: ids 6..9, pulse 2..5; saw 1; triangle 0
        ld a,(iy+4)
        ld c,a
        bit 6,c
        jr z,.np
        ld a,(iy+3)
        and 15
        ld b,a
        cpl
        and 15
        cp b
        jr c,.pm
        ld a,b
.pm:    srl a
        add a,2
        bit 4,c
        jr z,.have
        add a,4
        jr .have
.np:    bit 5,c
        ld a,1
        jr nz,.have
        xor a
.have:  ld c,a                          ; C = waveform id
        ld a,(snd_v)
        ld e,a
        ld d,0
        ld hl,scc_cur
        add hl,de
        ld a,(hl)
        cp c
        jr z,.done
        ld a,(scc_wch)
        cp 0xFF
        jr nz,.done                     ; one upload per frame: the other voice follows at the next frame
        ld (hl),c
        ld a,e
        ld (scc_wch),a
        ld l,c
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,scc_waves
        add hl,de
        ld de,scc_wave
        ld bc,32
        ldir
.done:  pop hl
        ret

scc_waves:
        include "sccwave.inc"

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
        ld (scc_act),a
        ld a,(scc_ok)
        or a
        jr z,.nosc
        ld a,(snd_playing)              ; SCC: while a song plays the tone voices go to it (the noise voices and the effects stay on the PSG)
        ld (scc_act),a
        xor a
        ld (scc_vol),a
        ld (scc_vol + 1),a
        ld (scc_vol + 2),a
.nosc:  ld ix,SNDV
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
.out:   ld a,(ix+0)                     ; volume = vol_tab[level / 16] * master / 15 (the SID amplitude is linear, the PSG volume steps are 3 dB: a linear mapping made the quiet SID sustains (the ambulance siren: sustain 4) almost inaudible)
        rrca
        rrca
        rrca
        rrca
        and 15
        ld e,a
        ld d,0
        ld hl,vol_tab
        add hl,de
        ld b,(hl)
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
        jp .write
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
        ld a,(scc_act)
        or a
        jr z,.psgt
        ld a,b
        or a
        jr z,.write                     ; (silent anyway)
        call scc_voice
        ld b,0                          ; the PSG voice stays silent
        jr .write
.psgt:  ld a,b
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
        ld a,l                          ; the division is only repeated when the frequency changed
        cp (ix+3)
        jr nz,.nnd
        ld a,h
        cp (ix+4)
        jr z,.ncached
.nnd:   ld (ix+3),l
        ld (ix+4),h
        call divk
        ld (ix+5),l
        ld (ix+6),h
.ncached:ld l,(ix+5)
        ld h,(ix+6)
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
.mix:   call bell_step
        ld a,7
        out (PSG_A),a
        ld a,(snd_mix)
        or 0x80
        out (PSG_D),a
        ld a,(scc_ok)
        or a
        jr z,.scx
        ld a,(scc_act)
        ld b,a
        ld a,(scc_prev)
        or b
        jr z,.scx
        ld a,b
        ld (scc_prev),a
        call scc_code                   ; the flush
.scx:   pop iy
        pop ix
        ret

; bell_step: the F1 feedback, a ding-dong on the PSG tone channel C for 24 frames (two notes of 12 frames, each decaying); clears the tone C bit of snd_mix while it rings
bell_step:
        ld a,(bell_t)
        or a
        ret z
        dec a
        ld (bell_t),a
        ld e,0x6B                       ; ding: ~1 kHz
        cp 12
        jr nc,.n1
        ld e,0x8F                       ; dong: ~780 Hz
        jr .n2
.n1:    sub 12
.n2:    add a,4                         ; volume 15 .. 4
        ld d,a
        ld a,4
        out (PSG_A),a
        ld a,e
        out (PSG_D),a
        ld a,5
        out (PSG_A),a
        xor a
        out (PSG_D),a
        ld a,10
        out (PSG_A),a
        ld a,d
        out (PSG_D),a
        ld hl,snd_mix
        res 2,(hl)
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


; ---- music: the rendered event streams (tools/render_music.py) replayed into the SID shadow at the C64 jiffy rate (50 ticks per second)
snd_tick:
        ld a,(snd_playing)
        or a
        jr z,.u
        ld a,(pal_pal)                  ; 50 Hz: a tick per frame; 60 Hz: 5 ticks per 6 frames
        or a
        jr nz,.t
        ld a,(mus_acc)
        add a,5
        cp 6
        jr c,.sv
        sub 6
        ld (mus_acc),a
        jr .t
.sv:    ld (mus_acc),a
        jr .u
.t:     call mus_step
.u:     jp snd_update

mus_step:
        ld a,(mus_cnt)
        or a
        jr z,.fire
        dec a
        ld (mus_cnt),a
        ret nz                          ; a record fires at the tick its dt runs out: dt ticks after the previous one (exactly the original timing)
.fire:  ld hl,(mus_ptr)
        ld a,(hl)                       ; dt of this record was consumed: the record is (dt, reg, value)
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
        ld hl,SID
        ld e,b
        ld d,0
        add hl,de
        ld (hl),c
        pop hl
.nop:   ld (mus_ptr),hl
        ld a,(hl)                       ; dt of the next record
        ld (mus_cnt),a
        or a
        jr z,.fire
        ret
.end:   xor a
        ld (snd_playing),a
        jr v3_init

snd_play:
        ld a,(snd_song)
        and 7
        add a,a
        ld l,a
        ld h,0
        ld de,song_tab
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        ex de,hl                        ; HL = event stream
        ld a,(hl)                       ; dt of the first record
        ld (mus_cnt),a
        ld (mus_ptr),hl
        xor a
        ld (mus_acc),a
        ld hl,SID                       ; the C64 driver starts from silent voices
        ld de,SID + 1
        ld bc,20
        ld (hl),0
        ldir
        ld a,1
        ld (snd_playing),a
        ld a,(mus_cnt)
        or a
        ret nz
        jp mus_step_first

mus_step_first:
        jp mus_step.fire

snd_stop:
        xor a
        ld (snd_playing),a
        ld hl,SID + 4                   ; gates off
        res 0,(hl)
        ld hl,SID + 11
        res 0,(hl)
        ld hl,SID + 18
        res 0,(hl)
v3_init:                                ; the thruster is voice 3 (noise): the engine only gates it, frequency $0617 and SR $64 come from its SID_INIT - the music used the voice meanwhile
        ld hl,0x0617
        ld (SID + 14),hl
        ld a,0x64
        ld (SID + 20),a
        ret

; pal_step (called by the ISR, once per page flip): the 4 conveyor rows (palette entries 10 12 13 15) step through the rainbow
pal_step:
        ld a,(pal_phase)
        inc a
        and 7
        ld (pal_phase),a
        ld e,a
        ld d,0
.pl:    ld hl,pal_idx
        ld c,d
        ld b,0
        add hl,bc
        ld a,(hl)
        out (VDP_C),a
        ld a,0x90
        out (VDP_C),a
        ld a,d
        add a,a
        add a,e
        and 7
        add a,a
        ld c,a
        ld hl,pal_seq
        add hl,bc
        ld a,(hl)
        out (VDP_P),a
        inc hl
        ld a,(hl)
        out (VDP_P),a
        inc d
        ld a,d
        cp 4
        jr nz,.pl
        ret
pal_idx:
        db 10,12,13,15
        include "palseq.inc"
; ---- speech: the 1 bit pulse trains of the C64 (run lengths) on the PSG: channel A tone and noise off, the volume register toggles between 0 and 15
UNITS_FRAME equ 728             ; the C64 counted 728 units of 27 us between two sync markers (one PAL frame)
speak_word:
        ld a,(snd_song)
        cp 9                    ; codes below 9 only set a variable in the original
        ret c
        ld b,a
        ld hl,voc_tab
.f:     ld a,(hl)
        or a
        ret z                   ; unknown word
        cp b
        jr z,.found
        inc hl
        inc hl
        inc hl
        jr .f
.found: inc hl
        ld e,(hl)
        inc hl
        ld d,(hl)
        ex de,hl                ; HL = stream
        ld a,7                  ; mixer: tone and noise off everywhere
        out (PSG_A),a
        ld a,0xBF
        out (PSG_D),a
        ld a,9
        out (PSG_A),a
        xor a
        out (PSG_D),a
        ld a,10
        out (PSG_A),a
        xor a
        out (PSG_D),a
        ld a,8                  ; the register that is toggled
        out (PSG_A),a
        ld de,0                 ; units played since the last sync marker
        ld c,0                  ; output level
.n:     ld a,(hl)
        inc hl
        cp 0xFF
        jr z,.end
        cp 0xFE
        jr z,.sync
        ld b,a
        ld a,c
        xor 15
        ld c,a
        out (PSG_D),a           ; the pulse edge
        ld a,b                  ; units played += N + 2
        add a,2
        add a,e
        ld e,a
        jr nc,.nc
        inc d
.nc:    call delay              ; N units
        jr .n
.sync:  push hl                 ; wait for the rest of the frame (728 units)
        ld hl,UNITS_FRAME
        or a
        sbc hl,de
        jr c,.nos
.sl:   ld a,h
        or a
        jr z,.last
        ld b,255
        call delay
        ld a,l
        sub 255
        ld l,a
        jr nc,.sl
        dec h
        jr .sl
.last:  ld b,l
        inc b
        dec b
        call nz,delay
.nos:  pop hl
        ld de,0
        jr .n
.end:  xor a
        out (PSG_D),a           ; silent
        ret

; delay: B units of about 27 us (the C64 loop of the original speech routine), B > 0
delay:  ld a,4
.in:   dec a
        jr nz,.in
        nop
        nop
        djnz delay
        ret

        include "voicedata.inc"
        include "musicdata.inc"

        ALIGN 16
vol_tab: db 0,4,5,7,8,9,9,10,11,12,12,13,13,14,14,15      ; round(15 * sqrt(level / 15))
atk_tab:                                ; level increase per frame (60 Hz) for the SID attack times 2 8 16 24 38 56 68 80 100 250 500 800 1000 3000 5000 8000 ms
        db 255,255,255,177,112,76,62,53,42,17,9,5,4,2,1,1
dec_tab:                                ; level decrease per frame for decay / release times 6 24 48 72 114 168 204 240 300 750 1500 2400 3000 9000 15000 24000 ms
        db 255,177,88,59,37,25,21,18,14,6,3,2,1,1,1,1

        ASSERT $ <= 0xC000
        SAVEBIN "../build/snd.bin", 0x8000, 0x4000
