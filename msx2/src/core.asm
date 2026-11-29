; Space Taxi MSX2 - resident core (page 1, bank 0).  The C64 engine image occupies 4000h-752Fh unchanged (tools/mkrom.py puts it there
; and patches the cartridge header over its first 16 bytes); this file is assembled at 7530h and must stay below 7F00h (MAPD table).
        DEVICE NOSLOT64K
        include "plat_equ.inc"

ENG_ENTRY       equ 0x8000              ; bank ENGINE: export table (3-byte JP per C64 vector slot, index = (c64 address - 4000h) / 3)
HOOKTAB         equ 0x8000              ; bank HOOKS: 25 words = address of each level's 6 hook entry words
P2TAB           equ 0x8000              ; bank PLAT2: jump table

P2_DISPLAY_INIT equ P2TAB + 0
P2_FRAME_SYNC   equ P2TAB + 3
P2_CHR_INIT     equ P2TAB + 6
P2_LOAD         equ P2TAB + 9
P2_CHR_UPDATE   equ P2TAB + 12
P2_FILE_LOAD    equ P2TAB + 15
P2_SAVE         equ P2TAB + 18

        org 0x4000
        db "AB"
        dw boot
        dw 0, 0, 0, 0, 0, 0
        ; (the rest of 4000h-752Fh is the C64 image: tools/mkrom.py writes it, this file only defines the header)

        org 0x7530
core_start:
; ------------------------------------------------------------------------------------------------ boot
boot:
        di
        im 1
        ld sp,PLAT_STACK
        ; page 2 (8000h-BFFFh) -> the cartridge's slot (as BIOS ENASLT)
        call 0x0138             ; RSLREG
        rrca
        rrca
        and 3
        ld c,a
        ld b,0
        ld hl,0xFCC1
        add hl,bc
        or (hl)
        ld c,a
        inc hl
        inc hl
        inc hl
        inc hl
        ld a,(hl)
        and 0x0C
        or c
        ld h,0x80
        call 0x0024             ; ENASLT
        di
        xor a
        ld (BANK_REG_4),a       ; page 1 = banks 0, 1 (our 16 KB bank 0)
        inc a
        ld (BANK_REG_6),a
        ld a,BANK_PLAT2
        call set_bank2
        ; ---- clear the RAM blocks (C000h .. PLAT_END)
        ld hl,0xC000
        ld de,0xC001
        ld bc,PLAT_END - 0xC001
        ld (hl),0
        ldir
        ld hl,0xF2B8            ; the platform variables above PLAT_END (pause, hs_erase, LOCUS ...): zero (pac_slot / pac_off are set by hs_load)
        ld de,0xF2B9
        ld bc,6
        ld (hl),0
        ldir
        ; ---- initial values: engine variable block and embedded cells come from the C64 image in ROM (same addresses)
        ld hl,0x7100
        ld de,VARB
        ld bc,0x200
        ldir
        ld ix,embinit
.emb:   ld l,(ix+0)             ; C64 source address (= ROM address)
        ld h,(ix+1)
        ld c,(ix+2)
        ld b,(ix+3)
        ld a,b
        or c
        jr z,.embd
        ld e,(ix+4)
        ld d,(ix+5)
        ldir
        ld bc,6
        add ix,bc
        jr .emb
.embd:  ld a,0xFF
        ld (curlevel),a
        ld a,(0xFFE8)           ; RG9SAV bit 1 = 50 Hz VDP
        and 2
        ld (pal_pal),a
        ; ---- display, charset (bank PLAT2)
        ld hl,P2_DISPLAY_INIT
        call p2_call
        ld hl,P2_CHR_INIT
        call p2_call
        ; ---- vblank counter: take over the BIOS interrupt hook H.KEYI
        ld a,0xC3
        ld (0xFD9A),a
        ld hl,isr_hook
        ld (0xFD9B),hl
        ld a,0xC9
        ld (0xFD9E),a           ; H.TIMI -> ret (the BIOS would scan the keyboard; we read the matrix ourselves)
        ld hl,SND_INIT          ; sound state and the PSG
        call snd_far
        ld a,BANK_ENGINE
        call set_bank2
        ld bc,0                 ; invariant of the translated code: B = D = 0 (X lives in C, Y in E)
        ld de,0
        jp ENG_ENTRY            ; interrupts stay disabled except while frame_sync waits            ; jp l_4000

isr_hook:                       ; H.KEYI: the BIOS has saved the registers; read (and clear) the VDP status, count the frame
        push af
        in a,(VDP_C)
        rlca
        jr nc,.n
        ld a,(frames)
        inc a
        ld (frames),a
        ld a,(pages_on)         ; page mode: show the next of the pg_n pages every pg_period frames (the ISR only runs while frame_sync waits: no VDP access is interrupted)
        or a
        jr z,.n
        ld a,(pg_cnt)
        inc a
        ld (pg_cnt),a
        push hl
        ld hl,pg_period
        cp (hl)
        pop hl
        jr c,.n
        xor a
        ld (pg_cnt),a
        ld a,(PGCUR)
        inc a
        push hl
        ld hl,pg_n
        cp (hl)
        pop hl
        jr c,.pg
        xor a
.pg:    ld (PGCUR),a
        rrca                    ; R#2 = page * 20h + 1Fh
        rrca
        rrca
        add a,0x1F
        out (VDP_C),a
        ld a,0x82
        out (VDP_C),a
        ld a,(anim_pal)
        or a
        jr z,.n
        ld hl,SND_PAL           ; the rainbow palette step lives in the sound bank
        call snd_far
.n:     pop af
        ret

; snd_far: HL = routine in the sound bank (8000h..); page 2 is restored
snd_far:
        ld a,(bank2)
        push af
        ld a,BANK_SND
        call setbank_p2
        call .j
        pop af
        call setbank_p2
        ret
.j:     jp (hl)

; the music calls of the translated engine (SID music driver replaced by the sound bank): A = song, registers are free but B = D = 0 afterwards
music_play_sel:                 ; the engine stored the song number at $CB01 (self-modified LDA #n)
        ld a,(MUS + 1)
music_play:
        ld (snd_song),a
        ld hl,SND_PLAY
        jr snd_ret
voice_speak:                    ; A = word code of the C64 speech routine ($9802): blocking, interrupts stay off
        ld (snd_song),a
        ld hl,SND_SPEAK
        jr snd_ret
plat_stop_music:
        ld hl,SND_STOP
snd_ret:
        call snd_far
snd_zero:
        ld bc,0
        ld de,0
        ret
plat_wait_song:                 ; A = song: start it, then wait for the end (one frame per call of plat_wait_vblank)
        call music_play
.w:     call plat_wait_vblank
        ld a,(snd_playing)
        or a
        jr nz,.w
        ld hl,0x1706            ; the engine's routine ends with SID_INIT: the random generator's seeds ($7171 / $7172) start from voice 3's frequency again (the demo flights depend on it)
        ld (VARB + 0x71),hl     ; $7171 = 06, $7172 = 17
        jr snd_zero



set_bank2:                      ; A = bank for page 2 (8000h-BFFFh)
        ld (bank2),a
        call setbank_p2
        ret

; setbank_p2: A = 16 KB bank for page 2 = the 8 KB banks 2A (8000h-9FFFh) and 2A + 1 (A000h-BFFFh) of the KonamiSCC mapper.  A and the flags are kept.
setbank_p2:
        push af
        add a,a
        ld (BANK_REG_8),a
        inc a
        ld (BANK_REG_A),a
        pop af
        ret

; ------------------------------------------------------------------------------------------------ calls between banks
; p2_call / eng_far: HL = routine in bank PLAT2 / ENGINE (8000h..BFFFh).  Pass A, F, BC, DE through in both directions; HL is lost.
; The caller's page-2 bank is restored afterwards.  (Calls nest: the saved bank lives on the stack.)
p2_call:
        ex af,af'
        ld a,(bank2)
        push af
        ld a,BANK_PLAT2
        ld (bank2),a
        call setbank_p2
        ex af,af'
        call jp_hl
        ex af,af'
        pop af
        ld (bank2),a
        call setbank_p2
        ex af,af'
        ret
eng_far:
        ex af,af'
        ld a,(bank2)
        push af
        ld a,BANK_ENGINE
        ld (bank2),a
        call setbank_p2
        ex af,af'
        call jp_hl
        ex af,af'
        pop af
        ld (bank2),a
        call setbank_p2
        ex af,af'
        ret
jp_hl:  jp (hl)

; bank_ldir: A = bank, HL = source (8000h..BFFFh of that bank), DE = destination (RAM), BC = length.  Page 2 is restored.
bank_ldir:
        ex af,af'
        ld a,(bank2)
        push af
        ex af,af'
        call setbank_p2
        ldir
        pop af
        call setbank_p2
        ret

; lz_decode: A = bank, HL = LZSS stream (tools/mkrom.py lzss), DE = destination (RAM).  Groups of 8 items behind a flag byte (MSB first): 1 = a literal byte, 0 = a match
; (2 bytes: offset low, then offset high nibble << 4 | length - 3; 1..4095 back, 3..18 long); offset 0 ends the stream.
; Returns HL = after the stream, DE = after the output.  Page 2 is restored.
lz_decode:
        ex af,af'
        ld a,(bank2)
        push af
        ex af,af'
        call setbank_p2
        ld c,0                  ; C = the flag bits (a set bit behind the last flag is the sentinel); 0 = empty
.bit:   sla c
        jr nz,.have
        ld c,(hl)               ; the next flag byte
        inc hl
        scf
        rl c
.have:  jr nc,.match
        ld a,(hl)               ; a literal
        inc hl
        ld (de),a
        inc de
        jr .bit
.match: ld a,(hl)
        inc hl
        ld b,(hl)
        inc hl
        push hl                 ; the stream
        push bc                 ; the flag bits (C)
        ld l,a                  ; HL = offset
        ld a,b
        rrca
        rrca
        rrca
        rrca
        and 15
        ld h,a
        or l
        jr z,.end
        ld a,b
        and 15
        add a,3
        ex de,hl                ; HL = destination, DE = offset
        push hl
        or a
        sbc hl,de               ; HL = the bytes to copy
        pop de                  ; DE = destination
        ld c,a
        ld b,0
        ldir
        pop bc
        pop hl
        jr .bit
.end:   pop bc
        pop hl
        pop af
        call setbank_p2
        ret

; ---- level hooks.  The engine calls hook_66..hook_75; the slot byte in LVP (4Ch = JMP, 60h = RTS written by the level code) tells whether the hook is on;
; the routine address of the loaded level comes from hookram (6 words copied from the HOOKS bank by the loader; 0 = none).
hook_66: ex af,af'
        ld a,(LVP + 0x66)
        cp 0x4C
        jr nz,hook_off
        ld hl,0
        jr hook_go
hook_69: ex af,af'
        ld a,(LVP + 0x69)
        cp 0x4C
        jr nz,hook_off
        ld hl,2
        jr hook_go
hook_6C: ex af,af'
        ld a,(LVP + 0x6C)
        cp 0x4C
        jr nz,hook_off
        ld hl,4
        jr hook_go
hook_6F: ex af,af'
        ld a,(LVP + 0x6F)
        cp 0x4C
        jr nz,hook_off
        ld hl,6
        jr hook_go
hook_72: ex af,af'
        ld a,(LVP + 0x72)
        cp 0x4C
        jr nz,hook_off
        ld hl,8
        jr hook_go
hook_75: ex af,af'
        ld a,(LVP + 0x75)
        cp 0x4C
        jr nz,hook_off
        ld hl,10
hook_go:                        ; AF' = caller's A/F, HL = 2 * slot index
        push de
        ex de,hl
        ld hl,hookram
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a                  ; HL = routine in the HOOKS bank (0 = none)
        pop de
        ld a,h
        or l
        jr z,hook_off
        ld a,(bank2)
        push af
        ld a,BANK_HOOKS
        ld (bank2),a
        call setbank_p2
        ex af,af'
        call jp_hl
        ex af,af'
        pop af
        ld (bank2),a
        call setbank_p2
        ex af,af'
        ret
hook_off:
        ex af,af'
        ret

; ------------------------------------------------------------------------------------------------ pointer mapping
; mapp: HL = C64 address -> HL = Z80 address.  Preserves A, flags, BC, DE.
mapp:
        push af
        push hl
        ld l,h
        ld h,MAPD >> 8
        ld a,(hl)               ; MAPD[c64 high byte]
        pop hl
        or a
        jr z,.id
        cp 0xFF
        jr z,.slow
        cp 0xFE
        jr z,.file
        add a,h
        ld h,a
.id:    pop af
        ret
.slow:  push bc
        push de
        ex de,hl                ; DE = address
        ld hl,maptab
.row:   ld c,(hl)
        inc hl
        ld b,(hl)               ; BC = start
        inc hl
        ld a,b
        or c
        jr z,.miss              ; end of table
        ld a,d                  ; address >= start ?
        cp b
        jr c,.skip
        jr nz,.ge
        ld a,e
        cp c
        jr c,.skip
.ge:    ld c,(hl)               ; BC = end
        inc hl
        ld b,(hl)
        inc hl
        ld a,d                  ; address < end ?
        cp b
        jr c,.hit
        jr nz,.skip2
        ld a,e
        cp c
        jr c,.hit
.skip2: inc hl                  ; skip delta
        inc hl
        jr .row
.skip:  inc hl                  ; skip end
        inc hl
        inc hl                  ; skip delta
        inc hl
        jr .row
.hit:   ld c,(hl)
        inc hl
        ld b,(hl)               ; BC = delta
        ex de,hl
        add hl,bc
        jr .out
.miss:  ex de,hl                ; identity
.out:   pop de
        pop bc
        pop af
        ret
.file:                          ; lazily loaded file pages (title $90-$97, logo $C6-$CD, ending $17-$1F, demo $09-$0B)
        push bc
        push de
        push hl
        ld a,h
        ld hl,P2_FILE_LOAD      ; A = high byte -> A = high byte in FBUF / DQ (the file is loaded on demand)
        call p2_call
        pop hl
        pop de
        pop bc
        ld h,a
        pop af
        ret

; chr_flag: HL = CHRFLAG entry of a glyph: flag it and put it in CHRLIST (preserves HL, DE)
chr_flag:
        ld a,(hl)
        or a
        ret nz
        ld a,(anim_g)           ; in page mode the animated glyph is not redrawn: its phases are pre-drawn in the 3 pages
        cp l
        jr nz,.go
        ld a,(pages_on)
        or a
        ret nz
.go:    ld (hl),1
        push de
        push hl
        ld a,(chr_n)
        cp 15
        jr nc,.ov
        ld e,a
        ld d,0
        ld a,l
        ld hl,CHRLIST
        add hl,de
        ld (hl),a
        ld hl,chr_n
        inc (hl)
        pop hl
        pop de
        ret
.ov:    ld a,1
        ld (chr_ovf),a
        pop hl
        pop de
        ret

; chr_mark: HL = Z80 address inside CHR that was written: the 6x8 glyph is rebuilt at the next frame sync.  Preserves everything.
chr_mark:
        push af
        push hl
        push de
        ld de,-CHR
        add hl,de
        srl h
        rr l
        srl h
        rr l
        srl h
        rr l                    ; L = glyph (offset / 8)
        ld h,CHRFLAG >> 8
        call chr_flag
        ld a,1
        ld (chr_any),a
        pop de
        pop hl
        pop af
        ret

        ALIGN 8
dbit:   db 0x80,0x40,0x20,0x10,8,4,2,1
; gc_inval: A = char written into the screen: its cached list of cells (plat2.asm gc_cells) is stale
gc_inval:
        ld hl,GCID
        cp (hl)
        jr z,.i
        inc l
        cp (hl)
        jr z,.i
        inc l
        cp (hl)
        jr z,.i
        inc l
        cp (hl)
        ret nz
.i:     ld a,l
        add a,4                 ; GCN = GCID + 4
        ld l,a
        ld (hl),0xFF
        ret

; dirty_hl: HL = Z80 address that was just written; if it is a screen/color RAM cell (< 1000) it is queued for redrawing.
; Preserves everything including flags.
dirty_hl:
        push af
        ld a,h
        sub SCR >> 8
        cp 8
        jp nc,.out
        push hl
        push bc
        push de
        cp 4
        jr nc,.col
        ; ---- a write into the screen RAM
        ld a,(gc_busy)          ; the cached cell list of the glyph written (if any) is stale
        or a
        jr nz,.s1
        push hl
        ld a,(hl)
        call gc_inval
        pop hl
.s1:    ld a,h
        sub SCR >> 8
        ld h,a                  ; HL = cell offset 0..1023
        cp 3
        jr c,.q
        ld a,l
        cp 0xE8
        jp nc,.pop              ; >= 1000: sprite pointer area etc.
        jr .q
        ; ---- a write into the colour RAM
.col:   sub 4
        ld h,a                  ; HL = cell offset 0..1023
        cp 3
        jr c,.c1
        ld a,l
        cp 0xE8
        jp nc,.pop
.c1:    ld a,h
        add a,SCR >> 8
        ld b,a
        ld c,l
        ld a,(bc)               ; the glyph the cell shows
        ld d,a
        cp 0x20                 ; a blank cell shows no ink: its colour needs no redraw (the title's colour cycle rewrites hundreds of them)
        jp z,.pop
        cp 0x84                 ; colour RAM writes of the title logo cells ($84) set the palette entry of the logo: no redraw
        jr z,.logo
        ld a,h                  ; the blinking indicators of the status panel (cells 10, 11 of rows 23 and 24, colour RAM): sprites switched on and off
        cp 3
        jr nz,.c2
        ld a,l
        sub 0xA2
        ld e,0
        cp 2
        jr c,.pnl
        sub 0x28
        inc e
        cp 2
        jr nc,.c2
.pnl:   ld a,d
        cp 0x68                 ; only while the cell shows the indicator glyph (not the title text)
        jr nz,.c2
        ld a,h
        add a,COL >> 8
        ld b,a
        ld a,(bc)
        and 15
        cp 11                   ; dark grey = off
        jr nz,.pset
        xor a
.pset:  ld hl,pnl_top          ; the C64 colour of the lit state (0 = off)
        bit 0,e
        jr z,.pst
        inc hl
.pst:   ld (hl),a
        jr .pop
.logo:  ld a,h
        add a,COL >> 8
        ld b,a
        ld a,(bc)
        and 15
        or 0x80
        ld (logo_col),a
        jr .pop
.c2:    ld a,(anim_pal)         ; palette animated cells: their colour writes need no redraw
        or a
        jr z,.q
        ld a,(anim_g)
        cp d
        jr z,.pop
.q:     push hl                 ; the cell offset: the dirty queue DQ gets it when the cell is newly flagged
        ld a,l                  ; bitmap: byte = off >> 3, bit mask from the table dbit
        and 7
        or dbit & 0xFF
        ld e,a
        ld d,dbit >> 8
        ld a,(de)
        ld b,a
        ld a,l
        rrca
        rrca
        rrca
        and 0x1F
        ld c,a
        ld a,h
        rrca
        rrca
        rrca
        and 0x60
        or c
        ld l,a
        ld h,DIRTYMAP >> 8
        ld a,b
        and (hl)
        jr nz,.qd               ; already queued
        ld a,b
        or (hl)
        ld (hl),a
        ld hl,(dirty_cnt)
        inc hl
        ld (dirty_cnt),hl
        pop de                  ; DE = cell offset
        ld a,(dq_n)
        cp DQ_SIZE
        jr nc,.qo
        ld l,a
        ld h,0
        add hl,hl
        ld bc,DQ
        add hl,bc
        ld (hl),e
        inc hl
        ld (hl),d
        ld hl,dq_n
        inc (hl)
        jr .pop
.qo:    ld a,1                  ; the queue is full: flush_dirty walks the bitmap
        ld (dq_full),a
        jr .pop
.qd:    pop de                  ; (already queued)
.pop:   pop de
        pop bc
        pop hl
        pop af
        ret
.out:   ld a,h                  ; a run-time pointer into CHR: the glyph must be rebuilt
        sub CHR >> 8
        cp 8
        jr nc,.ret
        push hl
        ld h,a
        srl h
        rr l
        srl h
        rr l
        srl h
        rr l                    ; L = glyph = offset / 8
        ld h,CHRFLAG >> 8
        call chr_flag
        ld a,1
        ld (chr_any),a
        pop hl
.ret:   pop af
        ret

; ------------------------------------------------------------------------------------------------ platform calls of the translated code
plat_wait_vblank:
        push bc
        push de
        push hl
        ld hl,P2_FRAME_SYNC
        call p2_call
        ld hl,SND_TICK
        call snd_far
        pop hl
        pop de
        pop bc
        ret

plat_delay:                     ; the C64 busy delay is X * ~1280 cycles (about X/15 PAL frames): wait that many frames (X = 0 means 256)
        push hl
        ld a,c
        or a
        jr nz,.n
        ld a,255
.n:     ld l,a
.w:     call plat_wait_vblank
        ld a,l
        sub 15
        ld l,a
        jr nc,.w
        ld c,0
        ld e,0
        pop hl
        xor a
        ret

plat_raster_off:
music_init:
        ret
plat_sid_init:                  ; the engine's SID_INIT ($4092): registers 0, voice 3 = noise $0617 (the thruster: the engine only gates it), SR $64, volume 15
        ld hl,SID
        ld de,SID + 1
        ld bc,0x1C
        ld (hl),b
        ldir
        ld hl,0x0617
        ld (SID + 0x0E),hl
        ld a,h
        ld (VARB + 0x71),a      ; the saved copies ($7171 high, $7172 low)
        ld a,l
        ld (VARB + 0x72),a
        ld hl,SID + 0x12
        ld (hl),0x80
        ld l,(SID + 0x14) & 0xFF
        ld (hl),0x64
        ld l,(SID + 0x18) & 0xFF
        ld (hl),0x0F
        ld e,b                  ; B = D = 0
        ld d,b
        ret

; ---- hardware reads of the translated code: the value comes back in A and the flags are exactly as they were (the carry may be live):
; the caller's A/F are parked in AF', the result is built in H.
hw_rd_joy:                      ; C64 PRA: bit0 up, bit1 down, bit2 left, bit3 right, bit4 fire (0 = pressed), bits 5, 6 = 1, bit 7 = 0
        ex af,af'
        push bc
        ld a,15
        out (0xA0),a
        in a,(0xA2)
        and 0xBF                ; joystick port 1
        out (0xA1),a
        ld a,14
        out (0xA0),a
        in a,(0xA2)             ; bit0 up, 1 down, 2 left, 3 right, 4 trigger A, 5 trigger B (0 = pressed)
        ld b,a
        rrca
        and b                   ; bit 4 = trigger A and trigger B
        and 0x10
        ld c,a
        ld a,b
        and 0x0F
        or c
        ld c,a                  ; C = joystick (1 = released)
        in a,(0xAA)             ; keyboard matrix row 8: space (bit0), left (4), up (5), down (6), right (7): 0 = pressed
        and 0xF0
        or 8
        out (0xAA),a
        in a,(0xA9)
        ld b,a
        ld a,c
        bit 5,b
        jr nz,.k1
        and 0xFE
.k1:    bit 6,b
        jr nz,.k2
        and 0xFD
.k2:    bit 4,b
        jr nz,.k3
        and 0xFB
.k3:    bit 7,b
        jr nz,.k4
        and 0xF7
.k4:    bit 0,b
        jr nz,.k5
        and 0xEF
.k5:    or 0x60                 ; bits 5, 6 = 1, bit 7 = 0: the idle value of CIA1 PRA on the C64 is $7F (the demo ends when PRA differs from it)
        ld h,a
        pop bc
        ex af,af'
        ld a,h
        ret
        include "collide.asm"
hw_rd_sid_rnd:                  ; SID oscillator 3: any pseudo random byte (R register)
        ld a,r
        ret
plat_exit:
        jp boot

; ---- KERNAL entry points: the engine only needs these to load files (replaced by the platform loader) and read keys
k_setnam:                       ; A = length, X (C) / Y (E) = name address (C64 address)
        ld (name_len),a
        ld a,c
        ld (name_ptr),a
        ld a,e
        ld (name_ptr + 1),a
        ret
k_load:                         ; the platform loader decides from the file name what to do (levels -> SCR/COL/LVP, other files are lazy)
        push bc
        push de
        push hl
        ld hl,P2_LOAD
        call p2_call
        pop hl
        pop de
        pop bc
        or a                    ; carry clear = no error
        ret
k_getin:                        ; the C64 keyboard buffer: one PETSCII code per key press (A = 0: none); the MSX matrix rows 0..8 are scanned, a held key is returned once
        push bc
        push de
        push hl
        in a,(0xAA)
        and 0xF0
        ld d,a                  ; D = the upper nibble of port C (kept)
        or 6
        out (0xAA),a
        in a,(0xA9)
        cpl
        and 1                   ; SHIFT (row 6 bit 0)
        ld (gk_sh),a
        ld hl,gk_tab
        ld b,0                  ; B = row
.row:   ld a,d
        or b
        out (0xAA),a
        in a,(0xA9)
        cpl
        ld c,a
        ld e,8                  ; E = bits left in the row
.bit:   srl c
        jr nc,.no
        ld a,(hl)
        or a
        jr nz,.got
.no:    inc hl
        dec e
        jr nz,.bit
        inc b
        ld a,b
        cp 9
        jr nz,.row
        xor a                   ; no key: the next press counts again
        ld (gk_last),a
        jr .end
.got:   ld c,a
        ld a,(gk_last)
        cp c
        ld a,0
        jr z,.end               ; still held
        ld a,c
        ld (gk_last),a
        cp '1'
        jr nz,.end
        ld a,(gk_sh)
        or a
        ld a,'1'
        jr z,.end
        ld a,'!'                ; SHIFT + 1
.end:   push af
        ld a,d
        or 8
        out (0xAA),a
        pop af
        pop hl
        pop de
        pop bc
        or a
        ret
gk_sh:  db 0
gk_last: db 0
gk_tab:                         ; PETSCII per matrix position (row * 8 + bit), 0 = no key
        db '0','1','2','3','4','5','6','7'
        db '8','9','-','=',0,0,0,0
        db 0,0,',','.',0,0,'A','B'
        db 'C','D','E','F','G','H','I','J'
        db 'K','L','M','N','O','P','Q','R'
        db 'S','T','U','V','W','X','Y','Z'
        db 0,0,0,0,0,0,0,0
        db 0,0x8C,0,0,0,0x14,0,0x0D      ; F5 = the C64 F8 ($8C): on the instructions page it clears the high scores
        db 0x20,0,0,0x14,0,0,0,0
k_stop:                         ; the C64 RUN/STOP = ESC here (keyboard row 7 bit 2, 0 = pressed): Z set when pressed
        push bc
        in a,(0xAA)
        and 0xF0
        or 7
        out (0xAA),a
        in a,(0xA9)
        pop bc
        and 0x04                ; bit 2 = 0 (ESC pressed): the result is 0 = Z set; not pressed: NZ
        ret

; plat_pause_poll: patched into the engine's pause check ($4FCB, called in every main loop pass and in the pause loop itself): F1 (keyboard row 6 bit 5) toggles the pause,
; written to bit 0 of $028D (SYS1 + 1Dh), the flag the engine tests (the C64 SHIFT / SHIFT LOCK).  While paused every call waits for a frame (display and sound keep going).  Keeps all registers.
plat_pause_poll:
        push af
        push bc
        in a,(0xAA)
        and 0xF0
        or 6
        out (0xAA),a
        in a,(0xA9)
        and 0x20                ; 0 = F1 pressed
        ld b,a
        ld a,(pause_prev)
        cp b
        jr z,.same
        ld a,b
        ld (pause_prev),a
        or a
        jr nz,.same             ; released: no edge
        ld a,(pause_on)         ; pressed: toggle
        xor 1
        ld (pause_on),a
        ld (SYS1 + 0x1D),a
        ld a,24                 ; the feedback bell (pause and resume)
        ld (bell_t),a
.same:  pop bc
        pop af
        push af
        ld a,(pause_on)
        or a
        jr z,.run
        call locus_poll
        pop af
        jp plat_wait_vblank     ; paused: one frame per pass
.run:   pop af
        ret
; locus_poll: while paused, the letters L O C U S typed one after the other (keyboard rows 2..5, the lowest pressed key) set cheat_next and end the pause: the level is left
locus_poll:
        push bc
        push de
        ld b,2
.r:     in a,(0xAA)
        and 0xF0
        or b
        out (0xAA),a
        in a,(0xA9)
        cpl
        or a
        jr nz,.hit
        inc b
        ld a,b
        cp 6
        jr nz,.r
        ld a,0xFF
        jr .cmp
.hit:   ld c,a
        ld d,0
.b:     srl c
        jr c,.g
        inc d
        jr .b
.g:     ld a,b
        sub 2
        add a,a
        add a,a
        add a,a
        add a,d
        sub 6                   ; letter index A = 0 .. Z = 25 (row 2: A = bit 6, B = bit 7)
        cp 26
        jr c,.cmp
        ld a,0xFF
.cmp:   ld hl,lc_last
        cp (hl)
        jr z,.out
        ld (hl),a
        cp 0xFF
        jr z,.out
        ld c,a
        ld a,(lc_pos)
        ld e,a
        ld d,0
        ld hl,lc_seq
        add hl,de
        ld a,(hl)
        cp c
        jr nz,.bad
        ld a,e
        inc a
        cp 5
        jr z,.done
        ld (lc_pos),a
        jr .out
.bad:   ld a,c
        cp 11                   ; L starts again
        ld a,0
        jr nz,.sp
        inc a
.sp:    ld (lc_pos),a
        jr .out
.done:  xor a
        ld (lc_pos),a
        inc a
        ld (cheat_next),a
        xor a
        ld (pause_on),a
        ld (SYS1 + 0x1D),a
.out:   pop de
        pop bc
        ret
lc_seq: db 11,14,2,20,18
k_readst:
        xor a
        ret
k_setlfs:
k_open:
k_close:
k_chkin:
k_chkout:
k_clrchn:
k_chrout:
k_clall:
        ret
k_save:                         ; nothing is saved: the KonamiSCC mapper has no SRAM (the engine's SAVE is dropped)
        push bc
        push de
        push hl
        ld hl,P2_SAVE
        call p2_call
        pop hl
        pop de
        pop bc
        or a
        ret

core_end:
        ASSERT core_end <= 0x7F00

; ---- data tables of the core
        include "maptab.inc"
        include "embinit.inc"

        ASSERT $ <= 0x7F00

        org 0x7F00
MAPD:
        include "mapd.inc"

        SAVEBIN "../build/core.bin", 0x4000, 0x4000
