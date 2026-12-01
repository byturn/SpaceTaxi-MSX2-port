; Space Taxi MSX2 - platform bank (bank 3, assembled at 8000h): display, charset, frame sync, file/level loader.
; Registers: everything may be clobbered here (callers save BC DE HL; the translated code keeps nothing live across a platform call).
        DEVICE NOSLOT64K
        include "plat_equ.inc"
        include "core_syms.inc"         ; addresses of the resident core routines (generated from core.sym by tools/mkrom.py)

        org 0x8000
        jp display_init                 ; +0
        jp frame_sync                   ; +3
        jp chr_init                     ; +6
        jp load_file                    ; +9
        jp chr_update                   ; +12
        jp file_map                     ; +15
        jp save_file                    ; +18

DATA_DIR        equ 0xA000              ; in bank DATA0 (= COLL, from A000h): file directory, 4 bytes per file: LZSS stream address, raw length
DATA_HEADS      equ DATA_DIR + 36       ; 16 raw bytes of the start of the files 4..8 (the ending and the demos H M S T)
DIR_CHR         equ 0
DIR_TITLE       equ 1
DIR_LOGO        equ 2
DIR_INST        equ 3
DIR_END         equ 4
DIR_DEMO        equ 5
LEVEL_DIR       equ 0x8000              ; in bank LEVELS: 3 bytes per level: bank, address

; ------------------------------------------------------------------------------------------------ VDP
vdp_reg:                        ; A = value, B = register
        out (VDP_C),a
        ld a,b
        or 0x80
        out (VDP_C),a
        ret

display_init:                   ; SCREEN 5, 212 lines, 16x16 sprites, palette, cleared
        ld a,0x06 : ld b,0 : call vdp_reg
        ld a,0x22 : ld b,1 : call vdp_reg       ; the screen stays off while the VRAM is cleared
        ld a,0x1F : ld b,2 : call vdp_reg
        ld a,0x08 : ld b,8 : call vdp_reg
        ld a,0xEF : ld b,5 : call vdp_reg
        xor a : ld b,11 : call vdp_reg
        ld a,0x0F : ld b,6 : call vdp_reg
        ld a,(pal_pal)
        or 0x80
        ld b,9 : call vdp_reg
        xor a : ld b,7 : call vdp_reg
        xor a : ld b,14 : call vdp_reg
        ld a,7 : ld b,18 : call vdp_reg
        xor a : ld b,23 : call vdp_reg
        ; palette
        ld hl,pal_tab
        ld b,0
.p:     ld a,b
        out (VDP_C),a
        ld a,0x90
        out (VDP_C),a
        ld a,(hl)
        inc hl
        out (VDP_P),a
        ld a,(hl)
        inc hl
        out (VDP_P),a
        inc b
        ld a,b
        cp 16
        jr c,.p
        ; clear the whole VRAM (display pages 0..3; page 0 includes the sprite tables, the cell atlas sits in the lines 212.. of page 2)
        ld ixl,0
.cp:    ld a,ixl
        ld b,14 : call vdp_reg
        ld hl,0
        call vdp_waddr
        ld bc,0x4000
        xor a
.c0:    out (VDP_D),a
        dec bc
        ld d,a
        ld a,b
        or c
        ld a,d
        jr nz,.c0
        inc ixl
        ld a,ixl
        cp 8
        jr nz,.cp

        ld a,0x62 : ld b,1 : call vdp_reg       ; clean: the screen on
        xor a
        ld b,14 : call vdp_reg
        call end_init
        jp sprite_init

vdp_waddr:                      ; HL = VRAM address (bits 14-0; A16..A14 are R#14)
        ld a,l
        out (VDP_C),a
        ld a,h
        and 0x3F
        or 0x40
        out (VDP_C),a
        ret

; ------------------------------------------------------------------------------------------------ frame sync
frame_sync:                     ; wait for the next vblank, then bring the screen up to date
.w:     ld a,(last_frame)
        ld b,a
.wl:    ei                      ; interrupts are only allowed while waiting: the ISR reads the VDP status, which would reset the address latch in the middle of a VRAM write
        halt
        di
        ld a,(frames)
        cp b
        jr z,.wl
        ld (last_frame),a
        xor a
        ld (coll_valid),a       ; the collision registers are recomputed on the next read
        call inst_check         ; instructions screen on / off
        call bg_check           ; background colour ($D021)
        call logo_palette       ; the title logo colour is a palette entry
        call gate_check
        call update_sprites     ; sprite tables first: they must be written during the vblank, not while the beam is drawing
        ld a,(chr_any)
        or a
        call nz,chr_update
        call wave_step
        call flush_dirty
        jp muse_update

        include "animphase.inc"
; ------------------------------------------------------------------------------------------------ cell drawing
; DE = cell offset (0..999): draw the 6x8 glyph SCR[off] in color COL[off] (4 bits per dot, black background) at the cell's VRAM address.
draw_cell:                      ; (char, colour) -> 6x8 image: kept in the atlas (VRAM page 2, lines 212..243 = the part that is not displayed; 128 slots, direct mapped, tags in TAGS), cells are HMMM copies of it.
        ld a,(dc_mode)          ; the plain case (no title / instructions / palette animation / background colour / page mode): a short path
        or a
        jp nz,.gen
        ld hl,celltab
        add hl,de
        add hl,de
        ld c,(hl)
        inc hl
        ld b,(hl)
        ld (dc_addr),bc
        ld hl,COL
        add hl,de
        ld a,(hl)
        and 15
        ld b,a                  ; B = colour
        ld hl,SCR
        add hl,de
        ld c,(hl)               ; C = char
        ld a,(lz_on)            ; level H: the bar glyphs are drawn as their current shape (pseudo glyph)
        or a
        jr z,.fl
        ld a,c
        sub 0x91
        cp 3
        jr nc,.fl
        ld l,a
        ld h,0
        ld a,l
        ld hl,lz_cur
        add a,l
        ld l,a
        ld c,(hl)
.fl:    ld a,d                  ; the barrier cells of the top row are shown by sprites: the background stays blank
        or a
        jr nz,.fg
        ld a,(gate_on)
        or a
        jr z,.fg
        ld a,e
        sub 18
        cp 4
        jr nc,.fg
        ld c,0x20
.fg:    ld a,c
        cp 0x68
        jr z,.f68
        cp 0x84
        jp z,.gen               ; (the title logo glyph: the general path knows its colour)
.fk:    ld a,(dc_chr)           ; the same image as the cell before: no atlas look up
        cp c
        jr nz,.fm
        ld a,(dc_col)
        cp b
        jr z,.fh
.fm:    ld a,c
        ld (dc_chr),a
        ld a,b
        ld (dc_col),a
        call atlas_get
        ld (dc_idx),a
.fh:    ld e,0
        jp cell_copy
.f68:   ld a,d                  ; the blinking indicator cells (10, 11 of rows 23, 24 showing glyph $68) are always drawn dark grey: a sprite lights them
        cp 3
        jr nz,.fk
        ld a,e
        cp 0xA2
        jr z,.q11
        cp 0xA3
        jr z,.q11
        cp 0xCA
        jr z,.q11
        cp 0xCB
        jr nz,.fk
.q11:   ld b,11
        jr .fk
.gen:   ld a,(anim_pal)         ; palette animated level: a cell that already shows the animated glyph (its colour is a palette entry) needs no redraw
        or a
        jr z,.go
        ld hl,SCR
        add hl,de
        ld a,(anim_g)
        cp (hl)
        push de
        call animmap_addr
        jr nz,.notanim
        ld b,a
        and (hl)
        jr z,.setbit
        pop de                  ; already drawn
        ret
.setbit: ld a,b
        or (hl)
        ld (hl),a
        pop de
        jr .go
.notanim: cpl
        and (hl)
        ld (hl),a
        pop de
.go:
        ld h,d                  ; In page mode (levels with a heavy pattern animation) every cell goes to the 3 display pages, the animated glyph in its 3 phases.
        ld l,e
        add hl,hl
        ld bc,celltab
        add hl,bc
        ld c,(hl)
        inc hl
        ld b,(hl)
        ld a,(title_on)         ; the title screen is stretched downwards: cell rows >= 17 are 6 lines lower, rows >= 18 12 lines lower
        or a
        jr z,.nsh
        ld hl,-720
        add hl,de
        ld hl,0x0600            ; 12 lines of 128 bytes
        jr c,.sh
        ld hl,-680
        add hl,de
        jr nc,.nsh
        ld hl,0x0300            ; 6 lines
.sh:    add hl,bc
        ld b,h
        ld c,l
.nsh:   ld (dc_addr),bc
        ld hl,COL
        add hl,de
        ld a,(hl)
        and 15
        ld b,a                  ; B = colour

        ld hl,SCR
        ld a,(inst_on)
        or a
        jr z,.sc
        ld hl,FBUF              ; the instructions screen: the text of TAXI_INST, black (colour 0) on the grey backdrop ($D021 = 15: the background colour mechanism draws the black text,
        ld a,b                  ; bg_check puts the normal palette back, so the old way - black in the palette entry 14 - only works without it)
        or a
        jr nz,.sc
        ld a,(bg_c64)
        or a
        jr nz,.sc
        ld b,14
.sc:    add hl,de
        ld c,(hl)               ; C = char
        ld a,(lz_on)            ; level H: the bar glyphs are drawn as their current shape (pseudo glyph)
        or a
        jr z,.nlz
        ld a,c
        sub 0x91
        cp 3
        jr nc,.nlz
        ld l,a
        ld h,0
        ld a,l
        ld hl,lz_cur
        add a,l
        ld l,a
        ld c,(hl)
.nlz:   ld a,(gate_on)          ; the barrier cells of the top row are shown by sprites: the background stays blank
        or a
        jr z,.ng
        ld a,d
        or a
        jr nz,.ng
        ld a,e
        sub 18
        cp 4
        jr nc,.ng
        ld c,0x20
.ng:    ld a,c
        cp 0x84                 ; the title logo: its colour is the palette entry LOGO_PAL
        jr nz,.n84
        ld b,LOGO_PAL
        jr .nf
.n84:   ld a,c                  ; the blinking indicator cells (10, 11 of rows 23, 24 showing glyph $68) are always drawn dark grey: a sprite lights them
        cp 0x68
        jr nz,.nf
        ld a,d
        cp 3
        jr nz,.nf
        ld a,e
        cp 0xA2
        jr z,.f11
        cp 0xA3
        jr z,.f11
        cp 0xCA
        jr z,.f11
        cp 0xCB
        jr nz,.nf
.f11:   ld b,11
.nf:    ld a,(bg_c64)           ; a background colour: the C64 colour 0 and the background colour change places (palette entry 0 is the background of the cells)
        or a
        jr z,.nb
        ld a,b
        cp 16
        jr nc,.nb
        or a
        jr nz,.n0
        ld a,(bg_c64)
        ld b,a
        jr .nb
.n0:    ld a,(bg_c64)
        cp b
        jr nz,.nb
        ld b,0
.nb:
        ld a,(pages_on)
        or a
        jr nz,.paged
        call atlas_get
        ld (dc_idx),a
        ld e,0
        jp cell_copy
.paged: ld a,(anim_g)
        cp c
        jr z,.anim
        call atlas_get
        ld (dc_idx),a
        ld e,0
.pl:    call cell_copy          ; the cell goes to every display page
        inc e
        ld a,(pg_n)
        cp e
        jr nz,.pl
        ret
.anim:  ld a,(anim_pal)
        or a
        ld a,b
        jr z,.nopal
        ld bc,(dc_addr)         ; palette animated: the colour is the palette entry of the cell's row
        ld a,c
        rlca
        ld a,b
        rla
        rrca
        rrca
        rrca
        and 31
        ld e,a
        ld d,0
        ld hl,anim_rowpal
        add hl,de
        ld a,(hl)
.nopal: ld (dc_col),a
        ld e,0
.al:    push de
        ld a,e                  ; colour | (phase + 1) << 4: the key of the phase image in the atlas
        inc a
        add a,a
        add a,a
        add a,a
        add a,a
        ld hl,dc_col
        add a,(hl)
        ld b,a
        ld a,(anim_g)
        ld c,a
        call atlas_get
        ld (dc_idx),a
        pop de
        push de
        call cell_copy
        pop de
        inc e
        ld a,(pg_n)
        cp e
        jr nz,.al
        ret

; inst_check: the engine shows its instructions page by VIC_MEMPTR = $F6 (screen at $3C00 = the file TAXI_INST): switch the screen source to FBUF and the palette to dark text on grey
inst_check:
        ld a,(VIC+0x18)
        cp 0xF6
        ld a,(inst_on)
        jr z,.is
        or a
        ret z
        xor a                   ; leave
        ld (inst_on),a
        ld a,0xFF
        ld (fbuf_id),a          ; FBUF no longer holds a known file: the title reloads it
        ld hl,pal_tab
        xor a
        call pal_put
        ld hl,pal_tab + 28
        ld a,14
        call pal_put
        jr .all
.is:    or a
        ret nz
        ld a,DIR_INST
        call file_load
        ld a,DIR_INST
        ld (fbuf_id),a
        ld a,1
        ld (inst_on),a
        ld hl,pal_tab + 30      ; backdrop = light grey, entry 14 = black
        xor a
        call pal_put
        ld hl,pal_tab
        ld a,14
        call pal_put
.all:   ld hl,DIRTYMAP
        ld de,DIRTYMAP + 1
        ld bc,124
        ld (hl),0xFF
        ldir
        ld hl,1000
        ld (dirty_cnt),hl
        ret

pal_lb: db 0x35,0x03            ; (R 3, G 3, B 5): the C64 light blue (6C5EB5) as close as 3 bit allows

; bg_check: the engine sets the background colour $D021 (level G, BLACK HOLE: black walls on dark grey): palette entry 0 (background of the cells, backdrop) takes that colour,
; the entry the colour normally has becomes black, draw_cell swaps the two C64 colours; the atlas is forgotten and the whole screen is redrawn
bg_check:
        ld a,(VIC + 0x21)
        and 15
        ld hl,bg_c64
        cp (hl)
        ret z
        ld (hl),a
        ld hl,pal_tab           ; the normal palette
        ld b,0
.r:     ld a,b
        call pal_put
        inc hl
        inc b
        ld a,b
        cp 16
        jr c,.r
        ld a,(bg_c64)
        or a
        jr z,.fl
        ld e,a
        ld d,0
        ld hl,c64msx
        add hl,de
        ld c,(hl)               ; the MSX entry of the background colour
        ld a,c
        add a,a
        ld e,a
        ld hl,pal_tab
        add hl,de
        ld a,(bg_c64)
        cp 14
        jr nz,.nlb
        ld hl,pal_lb            ; the high score screen ($D021 = 14): the light blue of the C64 (the palette's light blue is far brighter: white text 2.9 : 1 instead of 5.4 : 1)
.nlb:   xor a
        call pal_put            ; entry 0 = the background colour
        ld hl,pal_tab
        ld a,c
        call pal_put            ; its own entry = black
.fl:    ld hl,TAGS              ; forget the atlas, redraw everything
        ld b,128
.tg:    ld (hl),0
        inc hl
        ld (hl),0xFF
        inc hl
        djnz .tg
        ld hl,DIRTYMAP
        ld de,DIRTYMAP + 1
        ld bc,124
        ld (hl),0xFF
        ldir
        ld hl,1000
        ld (dirty_cnt),hl
        ld a,1
        ld (dq_full),a
        ret

pal_put:                        ; palette entry A <- the two bytes at HL
        out (VDP_C),a
        ld a,0x90
        out (VDP_C),a
        ld a,(hl)
        out (VDP_P),a
        inc hl
        ld a,(hl)
        out (VDP_P),a
        ret

; animmap_addr: DE = cell offset -> HL = byte of ANIMMAP, A = bit mask (Z flag set = the cell does not show the animated glyph: see the caller's compare)
animmap_addr:
        push af                 ; keep the caller's compare result (Z)
        ld h,d
        ld l,e
        srl h
        rr l
        srl h
        rr l
        srl h
        rr l
        ld bc,ANIMMAP
        add hl,bc
        ld a,e
        and 7
        ld b,a
        ld a,0x80
        jr z,.m
.s:     srl a
        djnz .s
.m:     ld b,a
        pop af                  ; flags of the compare back
        ld a,b
        ret

; atlas_get: B = colour (+ 16 * (phase + 1) for the animated glyph), C = char -> A = atlas slot holding the image (rendered now if it is not there yet)
atlas_get:
        ld a,b                  ; slot = (char + 37 * key) & 127
        add a,a
        add a,a
        ld e,a
        add a,a
        add a,a
        add a,a
        add a,e
        add a,b
        add a,c
        and 0x7F
        ld (dc_slot),a
        ld l,a
        ld h,0
        add hl,hl
        ld de,TAGS
        add hl,de
        ld a,(hl)               ; 2 way: the image is in this slot or in its partner (slot ^ 1), two images that map to the same slot do not evict each other
        cp c
        jr nz,.t2
        inc hl
        ld a,(hl)
        cp b
        jr nz,.mm
        ld a,(dc_slot)
        ret
.mm:    dec hl
.t2:    ld a,l
        xor 2
        ld l,a                  ; the partner's tag
        ld a,(hl)
        cp c
        jr nz,.mp
        inc hl
        ld a,(hl)
        cp b
        jr nz,.mm2
        ld a,(dc_slot)
        xor 1
        ld (dc_slot),a
        ret
.mm2:   dec hl
.mp:    inc hl                  ; not in the atlas: the victim is a free slot of the pair, else alternately one of them
        ld a,(hl)
        dec hl
        cp 0xFF
        jr z,.vp
        ld a,l
        xor 2
        ld l,a                  ; the slot itself
        inc hl
        ld a,(hl)
        dec hl
        cp 0xFF
        jr z,.miss
        ld a,(atlas_tg)
        xor 1
        ld (atlas_tg),a
        jr z,.miss
        ld a,l
        xor 2
        ld l,a
.vp:    ld a,(dc_slot)
        xor 1
        ld (dc_slot),a
.miss:  ld (hl),c               ; render the image, store it in the slot
        inc hl
        ld (hl),b
        ld a,b
        and 15
        add a,a
        add a,a
        ld ixl,a                ; color * 4: index into PAIRTAB
        ld a,b
        cp 16
        jr nc,.ph
        ld l,c
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,CH6
        add hl,de               ; HL = glyph rows
        jr .hl
.ph:    rrca                    ; the phase image: animphase + 8 * phase
        rrca
        rrca
        rrca
        and 15
        dec a
        add a,a
        add a,a
        add a,a
        ld l,a
        ld h,0
        ld de,animphase
        add hl,de
        ld a,(anim_tab)
        ld e,a
        ld d,0
        add hl,de
.hl:    ld de,CBUF
        ld iyl,8
.br:    ld a,(hl)
        inc hl
        ld ixh,a
        rlca
        rlca
        and 3
        add a,ixl
        ld c,a
        ld b,PAIRTAB >> 8
        ld a,(bc)
        ld (de),a
        inc de
        ld a,ixh
        rrca
        rrca
        rrca
        rrca
        and 3
        add a,ixl
        ld c,a
        ld a,(bc)
        ld (de),a
        inc de
        ld a,ixh
        rrca
        rrca
        and 3
        add a,ixl
        ld c,a
        ld a,(bc)
        ld (de),a
        inc de
        dec iyl
        jr nz,.br
.w0:    in a,(VDP_C)            ; a running copy may still read this slot
        rrca
        jr c,.w0
        ld a,5                  ; R#14 = 5: A16..A14 = 101b: page 2 from line 128 (VRAM 14000h..17FFFh), the atlas starts at 16A00h = line 212 of page 2
        out (VDP_C),a
        ld a,0x8E
        out (VDP_C),a
        ld a,(dc_slot)
        ld b,a
        and 0x60                ; line offset: (idx >> 5) * 8 lines * 128 bytes = (idx & 60h) << 5
        rrca
        rrca
        rrca
        add a,0x6A              ; 40h (write) + 2A00h >> 8 (16A00h - 14000h)
        ld d,a
        ld a,b
        and 31                  ; byte offset: (idx & 31) * 3
        ld c,a
        add a,a
        add a,c
        ld e,a
        ld hl,CBUF
        ld c,VDP_D
        ld b,8
.row:   ld a,e
        out (VDP_C),a
        ld a,d
        out (VDP_C),a
        outi
        outi
        outi
        inc b                   ; outi counts B down: keep the row counter in B
        inc b
        inc b
        ld a,e                  ; next line: +128
        add a,0x80
        ld e,a
        jr nc,.nx
        inc d
.nx:    djnz .row
        ld a,(dc_slot)
        ret

; cell_copy: HMMM from atlas slot (dc_idx) to the cell at dc_addr in display page E
cell_copy:
        ld a,(dc_idx)
        ld hl,cc_last           ; the same atlas slot as the previous copy: SX / SY are in CMDBLK already
        cp (hl)
        jr z,.sd
        ld (hl),a
        ld b,a
        and 31
        ld c,a
        add a,a
        add a,c
        add a,a                 ; (idx & 31) * 6 = x of the slot (dots)
        ld (CMDBLK),a
        ld a,b
        and 0x60
        rrca
        rrca                    ; (idx >> 5) * 8 + 212 = y of the slot inside page 2 (low byte; the high byte is 2)
        add a,212
        ld (CMDBLK + 2),a
.sd:    ld bc,(dc_addr)
        ld a,c
        and 0x7F
        add a,a
        ld (CMDBLK + 4),a
        ld a,c
        rlca
        ld a,b
        rla
        ld (CMDBLK + 6),a
        ld a,e                  ; destination page = high byte of DY
        ld (CMDBLK + 7),a
.cw:    in a,(VDP_C)            ; S#2 bit 0 = command executing
        rrca
        jr c,.cw
        ld a,32                 ; R#17 = 32: the next 15 bytes go to R#32..R#46
        out (VDP_C),a
        ld a,0x91
        out (VDP_C),a
        ld hl,CMDBLK
        ld bc,0x0F00 + 0x9B
        otir
        ret

; pages_decide: page mode (3 display pages, animated glyph $67 pre-drawn in its 3 phases) for levels that fill the screen with it (TELEPORTS)
pages_decide:
        ld a,(pages_arm)
        or a
        jr z,.off
        ld hl,SCR
        ld bc,1000
        ld d,16
.c:     ld a,(anim_g)
        cpir
        jr nz,.off
        dec d
        jr z,.on
        ld a,b
        or c
        jr nz,.c
.off:   xor a
        ld (pages_on),a
        call pal_restore
        jr .set
.on:    ld a,1
        ld (pages_on),a
        ld a,3                  ; the pages of the page mode (3: TELEPORTS and ELECTROIDS; 4 is possible: pages 0..3)
        ld (pg_n),a
.set:   ld hl,ANIMMAP
        ld de,ANIMMAP + 1
        ld bc,124
        ld (hl),0
        ldir
        xor a
        ld (PGCUR),a
        ld (pg_cnt),a
        ld a,0x1F               ; R#2: display page 0
        out (VDP_C),a
        ld a,0x82
        out (VDP_C),a
        ret

pal_idx:
        db 10,12,13,15
; pal_restore: palette entries 10 12 13 15 back to their normal colours
pal_restore:
        ld hl,pal_idx
        ld b,4
.r:     ld a,(hl)
        inc hl
        push hl
        push bc
        out (VDP_C),a
        ld c,a
        ld a,0x90
        out (VDP_C),a
        ld a,c
        add a,a
        ld e,a
        ld d,0
        ld hl,pal_tab
        add hl,de
        ld a,(hl)
        out (VDP_P),a
        inc hl
        ld a,(hl)
        out (VDP_P),a
        pop bc
        pop hl
        djnz .r
        ld a,(bg_c64)           ; a background colour is set: the entry that holds black for it (see bg_check) may have been restored above
        or a
        ret z
        ld e,a
        ld d,0
        ld hl,c64msx
        add hl,de
        ld a,(hl)
        ld hl,pal_tab
        jp pal_put

anim_rowpal:                    ; ELECTROIDS: cell row -> palette entry of that conveyor row
        db 0,0,0,0,0,10,0,0,0,12,0,0,0,13,0,0,0,15,0,0,0,0,0,0,0,0,0,0,0,0,0,0

atlas_inval:                    ; the slots of glyph A are (A + 37 * key) & 127 for the keys = colour (0..15), the animated glyph also has phase images (keys up to 79)
        ld c,a
        ld a,(anim_g)
        cp c
        ld b,16
        jr nz,.go
        ld b,80
.go:    ld a,c
.k:     and 0x7F
        ld e,a
        ld d,0
        ld hl,TAGS
        add hl,de
        add hl,de
        ld a,(hl)
        cp c
        jr nz,.n
        inc hl
        ld (hl),0xFF
        dec hl
.n:     ld a,l                  ; the partner slot (slot ^ 1) too
        xor 2
        ld l,a
        ld a,(hl)
        cp c
        jr nz,.n2
        inc hl
        ld (hl),0xFF
.n2:    ld a,e
        add a,37
        djnz .k
        ret

flush_dirty:                    ; draw the cells flagged in DIRTYMAP (the queue DQ is only a hint now): at most a budget per call so an animated glyph
        ld a,0xFF               ; with hundreds of cells does not freeze the game; a big change (level start) is drawn in one go
        ld (dc_chr),a           ; the cell cache of draw_cell is stale (glyphs may have changed)
        ld (dc_col),a
        ld (cc_last),a          ; CMDBLK may have been used for something else
        ld hl,(dirty_cnt)
        ld a,h
        or l
        ld hl,dq_full
        or (hl)
        ld hl,fd_pend
        or (hl)
        ld hl,dq_n
        or (hl)
        ret z
        ld a,2                  ; status register 2 (command executing flag) is read while cells are copied
        out (VDP_C),a
        ld a,0x8F
        out (VDP_C),a
        call title_update
        ld a,(anim_pal)         ; the mode of draw_cell: 0 = plain (the short path)
        ld hl,title_on
        or (hl)
        ld hl,inst_on
        or (hl)
        ld hl,bg_c64
        or (hl)
        ld hl,pages_on
        or (hl)
        ld (dc_mode),a
        ld a,(dq_full)          ; the dirty queue holds every flagged cell (no overflow, nothing left over): walk it instead of the bitmap
        ld hl,fd_pend
        or (hl)
        jp nz,.bmp
        ld a,(dq_n)
        or a
        jr z,.qend
        cp QBUD                 ; at most QBUD cells per frame sync: a burst of cells is spread over several frames (the frame time of the engine and the rest of the sync stays even)
        jr c,.qb
        ld a,QBUD
.qb:    ld b,a
        ld (fd_qn),a
        ld hl,DQ
.ql:    ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        push hl
        push bc
        push de
        ld a,e                  ; clear the cell's bit in DIRTYMAP
        and 7
        or dbit & 0xFF
        ld l,a
        ld h,dbit >> 8
        ld a,(hl)
        cpl
        ld c,a
        ld a,e
        rrca
        rrca
        rrca
        and 0x1F
        ld b,a
        ld a,d
        rrca
        rrca
        rrca
        and 0x60
        or b
        ld l,a
        ld h,DIRTYMAP >> 8
        ld a,(hl)
        and c
        ld (hl),a
        pop de
        ld a,d
        cp 3
        jr c,.qn
        ld a,e
        cp 0x48                 ; (the publisher logo check, see below)
        jr c,.qn
        xor a
        ld (muse_drawn),a
.qn:    call draw_cell
        pop bc
        pop hl
        djnz .ql
.qend:  ld a,(fd_qn)             ; the cells that did not fit stay queued (their bits are still flagged)
        ld c,a
        ld a,(dq_n)
        sub c
        ld (dq_n),a
        jr z,.q0
        add a,a                 ; the remaining entries move to the start of the queue
        ld c,a
        ld b,0
        ld hl,DQ + QBUD * 2
        ld de,DQ
        ldir
.q0:    xor a
        ld (fd_qn),a
        ld (fd_pend),a
        call title_gaps
.dq:    in a,(VDP_C)
        rrca
        jr c,.dq
        xor a
        out (VDP_C),a
        ld a,0x8F
        out (VDP_C),a
        ld hl,0
        ld (dirty_cnt),hl
        ret
.bmp:   ld hl,(dirty_cnt)
        ld de,500
        or a
        sbc hl,de
        ld hl,150
        jr c,.bud
        call gc_clear           ; the screen was (re)loaded: no cached cell lists
        call pages_decide       ; a full redraw: decide how the screen is shown
        ld a,(pages_on)         ; dc_mode was made before the decision: page mode needs the long path of draw_cell (the cells go to every page)
        ld hl,dc_mode
        or (hl)
        ld (hl),a
        ld hl,1000
.bud:   ld (fd_bud),hl
        ld hl,DIRTYMAP
        ld (fd_ptr),hl
        ld a,0xFF
        ld (DIRTYMAP + 125),a   ; sentinel: the fast scan below always finds a non-zero byte
.byte:  ld hl,(fd_ptr)
.sk:    ld a,(hl)
        inc hl
        or a
        jr z,.sk
        dec hl
        ld (fd_ptr),hl
        ld de,-DIRTYMAP
        add hl,de               ; HL = byte index
        ld a,l
        cp 125
        jr z,.alldone
        add hl,hl
        add hl,hl
        add hl,hl
        ld (fd_cell),hl         ; first cell of this byte
        ld a,0x80
        ld (fd_mask),a
.bit:   ld hl,(fd_ptr)
        ld a,(hl)
        or a
        jr z,.nextb             ; the byte is empty now: the rest of its bits need no look
        ld a,(fd_mask)
        and (hl)
        jr z,.nbit
        ld a,(fd_mask)
        cpl
        and (hl)
        ld (hl),a
        ld de,(fd_cell)
        ld a,d
        cp 3
        jr c,.nm
        ld a,e
        cp 0x48                 ; cell 840 = row 21: the publisher logo bitmap lives below; only cells drawn there may damage it
        jr c,.nm
        xor a
        ld (muse_drawn),a
.nm:    call draw_cell
        ld hl,(fd_bud)
        dec hl
        ld (fd_bud),hl
        ld a,h
        or l
        jr z,.stop
.nbit:  ld hl,(fd_cell)
        inc hl
        ld (fd_cell),hl
        ld a,(fd_mask)
        srl a
        ld (fd_mask),a
        jr nz,.bit
.nextb: ld hl,(fd_ptr)
        inc hl
        ld (fd_ptr),hl
        jr .byte
.alldone:
        xor a                   ; everything is drawn
        ld (fd_pend),a
        jr .done
.stop:  ld a,1                  ; budget used up: the rest follows at the next frame sync
        ld (fd_pend),a
.done:  call title_gaps
        call title_shift
.dw:    in a,(VDP_C)
        rrca
        jr c,.dw
        xor a                   ; back to status register 0 (the ISR reads it)
        out (VDP_C),a
        ld a,0x8F
        out (VDP_C),a
        ld hl,0
        ld (dirty_cnt),hl
        xor a
        ld (dq_n),a
        ld (dq_full),a
        ld a,(fbuf_id)          ; the ending file keeps its last page in DQ: the queue stays switched off
        cp 4
        ret nz
        ld a,1
        ld (dq_full),a
        ld a,DQ_SIZE
        ld (dq_n),a
        ret

; ---- the stretched title screen (credit line "MSX2 Conversion ..." in row 17 gets a gap above and below: rows >= 17 are 6 lines lower, rows >= 18 12 lines lower)
; title_update: title_on = the screen shows the title (the credit line in row 17); on a change the display is cleared and every cell is redrawn
title_update:
        ld hl,SCR + 17 * 40 + 6
        ld a,(hl)
        cp 0x4D                 ; 'M'
        jr nz,.no
        inc hl
        ld a,(hl)
        cp 0x53                 ; 'S'
        jr nz,.no
        inc hl
        ld a,(hl)
        cp 0x58                 ; 'X'
        jr nz,.no
        ld a,1
        jr .set
.no:    xor a
.set:   ld hl,title_on
        cp (hl)
        ret z
        ld (hl),a
        xor a
        ld (title_sh),a
        ld hl,DIRTYMAP
        ld de,DIRTYMAP + 1
        ld bc,124
        ld (hl),0xFF
        ldir
        ld hl,1000
        ld (dirty_cnt),hl
        ld a,1
        ld (dq_full),a
        ld hl,fillblk           ; clear the whole display page
        jr vdp_cmd15
; title_gaps: the vertical frame lines at the left and right edge are continued over the two gaps (6 lines copied from the cell above)
title_gaps:
        ld a,(title_on)
        or a
        ret z
        ld de,gapblk
        ld b,4
.g:     push bc
        ex de,hl
        ld de,SBUF
        ld bc,15
        ldir
        push hl
        ld hl,SBUF + 2        ; DY = SY + 6
        ld a,(hl)
        add a,6
        ld (SBUF + 6),a
        ld hl,SBUF
        call vdp_cmd15
        pop de
        pop bc
        djnz .g
        ret

; title_shift: once the title is completely drawn the credit line (cell row 17, y 142..149, cells 6..32) is moved 3 dots right (LMMM right to left, so the overlap is safe)
title_shift:
        ld a,(title_on)
        or a
        ret z
        ld a,(fd_pend)
        or a
        ret nz
        ld a,(title_sh)
        or a
        ret nz
        inc a
        ld (title_sh),a
        ld hl,shiftblk
        call vdp_cmd15
        ld hl,shclr
        jp vdp_cmd15
shiftblk: dw 213,142,216,142,162,8
        db 0,4,0x90             ; LMMM imp, DIX = 1
shclr:  dw 0,0,52,142,3,8
        db 0,0,0x80             ; LMMV colour 0

vdp_cmd15:                      ; send the 15 byte command block at HL to R#32..R#46 once the VDP is idle
.w:     in a,(VDP_C)
        rrca
        jr c,.w
        ld a,32
        out (VDP_C),a
        ld a,0x91
        out (VDP_C),a
        ld bc,0x0F00 + 0x9B
        otir
        ret
fillblk: dw 0,0,0,0,256,212
        db 0,0,0x80             ; LMMV, colour 0
gapblk: dw 16,130,16,0,6,6        ; SX SY DX DY NX NY: left edge, below row 16
        db 0,0,0xD0
        dw 250,130,250,0,6,6
        db 0,0,0xD0
        dw 16,144,16,0,6,6
        db 0,0,0xD0
        dw 250,144,250,0,6,6
        db 0,0,0xD0

; ------------------------------------------------------------------------------------------------ charset
; chr_init: CHR <- charset file from the data bank (C64 8x8 rows), CH6 <- the 6x8 resampled glyphs
chr_init:
        ld hl,CMDBLK            ; VDP command block for HMMM: SX SY DX DY are filled in as needed
        ld de,CMDBLK + 1
        ld bc,14
        ld (hl),0
        ldir
        ld a,6
        ld (CMDBLK + 8),a       ; NX
        ld a,8
        ld (CMDBLK + 10),a      ; NY
        ld a,0xD0
        ld (CMDBLK + 14),a      ; HMMM
        ld a,2
        ld (CMDBLK + 3),a       ; SY high byte: the atlas lives in page 2 (lines 468..499)
        ld hl,TAGS              ; atlas empty
        ld b,128
.tg:    ld (hl),0
        inc hl
        ld (hl),0xFF
        inc hl
        djnz .tg
        ld hl,CCACHE            ; empty conversion cache (all zero = blank glyph -> blank glyph)
        ld de,CCACHE + 1
        ld bc,111
        ld (hl),0
        ldir
        xor a
        ld (cc_next),a
        ld a,DIR_CHR
        call dir_get            ; HL = the LZSS stream of the charset
        ld de,CHR
        ld a,BANK_DATA0
        call lz_decode
        ld hl,CHR
        ld de,CH6
        ld b,0                  ; 256 glyphs
.cg:    push bc
        push hl
        push de
        ld a,b                  ; code = 256 - B (B = 0 first): codes $E0..$FF are graphics
        dec a
        cp 32
        sbc a,a
        and 1
        ld (conv_gfx),a
        call conv_glyph
        xor a
        ld (conv_gfx),a
        pop de
        pop hl
        ld bc,8
        add hl,bc
        ex de,hl
        add hl,bc
        ex de,hl
        pop bc
        djnz .cg
        ld hl,ovr_tab           ; the hand drawn glyphs replace the converted ones
        ld b,OVR_N
.ov:    ld a,(hl)
        inc hl
        push hl
        push bc
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,CH6
        add hl,de
        ex de,hl
        pop bc
        pop hl
        ld c,8
.oc:    ld a,(hl)
        ld (de),a
        inc hl
        inc de
        dec c
        jr nz,.oc
        djnz .ov
        ld hl,DIRTYMAP          ; the first frame sync draws everything
        ld de,DIRTYMAP + 1
        ld bc,124
        ld (hl),0xFF
        ldir
        ld hl,1000
        ld (dirty_cnt),hl
        ld a,1
        ld (dq_full),a
        ret

; ---- conv_glyph: HL = 8 C64 rows, DE = 8 rows of 6 dots (bits 7-2).  Same algorithm as tools/glyph6.py (see there for the rules).  Clobbers everything.
conv_glyph:                     ; wrapper: inverse-video boxes (full frame of ink, e.g. the panel digits) are converted through their holes
        ld (conv_dst),de
        ld a,(hl)
        cp 0xFF
        jp nz,conv_core
        push hl
        ld de,7
        add hl,de
        ld a,(hl)
        pop hl
        cp 0xFF
        jr z,.rows
        ld de,(conv_dst)
        jp conv_core
.rows:  push hl
        ld b,8
.ck:    ld a,(hl)
        and 0x81
        cp 0x81
        jr nz,.no
        inc hl
        djnz .ck
        pop hl
        ld de,gsrc              ; hole glyph: rows 0 and 7 empty, rows 1-6 inverted
        xor a
        ld (de),a
        inc de
        inc hl
        ld b,6
.iv:    ld a,(hl)
        cpl
        ld (de),a
        inc hl
        inc de
        djnz .iv
        xor a
        ld (de),a
        ld hl,gsrc
        ld de,(conv_dst)
        call conv_core
        ld de,(conv_dst)        ; frame rows full, hole rows inverted back
        ld a,0xFC
        ld (de),a
        inc de
        ld b,6
.fx:    ld a,(de)
        cpl
        and 0xFC
        ld (de),a
        inc de
        djnz .fx
        ld a,0xFC
        ld (de),a
        ret
.no:    pop hl
        ld de,(conv_dst)
        jp conv_core

conv_core:
        ld (gsrcp),hl
        push de
        push hl
        ld hl,gcols             ; transpose: gcols[c] bit r = row r bit (7-c)
        ld de,gcols + 1
        ld bc,7
        ld (hl),0
        ldir
        pop hl
        push hl
        ld d,1
        ld e,8
.tr:    ld a,(hl)
        inc hl
        ld c,a
        ld ix,gcols
        ld b,8
.tc:    rl c
        jr nc,.tn
        ld a,(ix+0)
        or d
        ld (ix+0),a
.tn:    inc ix
        djnz .tc
        sla d
        dec e
        jr nz,.tr
        pop hl                  ; source rows
        ld a,(conv_gfx)
        or a
        jr z,.ntg
        push hl                 ; codes $E0..$FF (level graphics such as the soldier of level Y): never merged like text; ink that fits into 6 dots is
        ld b,8                  ; cut out of the 8 dots as it is (columns 1..6, else 0..5, else 2..7), only wider ink is resampled
        xor a
.ink:   or (hl)
        inc hl
        djnz .ink
        pop hl
        ld c,a                  ; C = columns with ink
        and 0x81
        ld a,1                  ; (the flags stay from AND) shift 1: columns 1..6
        jr z,.win
        ld a,c
        and 0x03
        ld a,0                  ; shift 0: columns 0..5
        jr z,.win
        ld a,c
        and 0xC0
        ld a,2                  ; shift 2: columns 2..7
        jr nz,.wd               ; 7 or 8 columns of ink
.win:   pop de
        ld b,8
        or a
        jr z,.w0
        cp 2
        jr z,.w2
.w1:    ld a,(hl)
        inc hl
        add a,a
        and 0xFC
        ld (de),a
        inc de
        djnz .w1
        ret
.w2:    ld a,(hl)
        inc hl
        add a,a
        add a,a
        and 0xFC
        ld (de),a
        inc de
        djnz .w2
        ret
.w0:    ld a,(hl)
        inc hl
        and 0xFC
        ld (de),a
        inc de
        djnz .w0
        ret
.wd:    bit 0,c                 ; 7 columns of ink: the edge column with fewer dots is cut off; 8 columns: the cheapest neighbours are merged (limit 6 for graphics, 5 for text)
        jr nz,.wd1
        ld a,(gcols + 6)        ; ink in columns 0..6: shift 1 loses column 0, shift 0 loses column 6
        call popcount
        ld e,a
        ld a,(gcols)
        call popcount
        cp e
        ld a,1
        jr c,.win
        jr z,.win
        xor a
        jr .win
.wd1:   bit 7,c
        jr nz,.text             ; all 8 columns
        ld a,(gcols + 7)        ; ink in columns 1..7: shift 1 loses column 7, shift 2 loses column 1
        call popcount
        ld e,a
        ld a,(gcols + 1)
        call popcount
        cp e
        ld a,2
        jr c,.win
        ld a,1
        jr .win
.ntg:
        ld a,(gcols)
        or a
        jr z,.text
.graph: pop de                  ; graphic glyph (ink in column 0): area resample per row
        ld b,8
.gr:    ld a,(hl)
        inc hl
        push hl
        ld h,RESAMP >> 8
        ld l,a
        ld a,(hl)
        pop hl
        ld (de),a
        inc de
        djnz .gr
        ret
.text:  ld hl,gcols             ; first ink column
        ld b,0
.fl:    ld a,(hl)
        or a
        jr nz,.fo
        inc hl
        inc b
        ld a,b
        cp 8
        jr c,.fl
        pop de                  ; empty glyph
        ld b,8
        xor a
.ez:    ld (de),a
        inc de
        djnz .ez
        ret
.fo:    ld c,b                  ; C = first column
        ld hl,gcols + 7         ; last ink column
        ld b,7
.ll:    ld a,(hl)
        or a
        jr nz,.lo
        dec hl
        dec b
        jr .ll
.lo:    ld a,b
        sub c
        inc a
        ld (gw),a               ; width
        ld a,(conv_gfx)
        or a
        jr nz,.wide             ; graphics: no right edge / slope rule here
        ld a,(gcols + 7)
        or a
        jr z,.wide
        ld a,(gw)
        cp 5
        jr c,.grp
        ld hl,(gsrcp)           ; wide ink touching the right edge: graphics (slopes) when every row is a run of ink ending at the right edge
        ld b,8
.ra:    ld a,(hl)
        inc hl
        or a
        jr z,.rn
        ld d,a
        inc a
        and d
        jr nz,.wide
.rn:    djnz .ra
.grp:   ld hl,(gsrcp)           ; narrow ink touching the right edge (border lines, corners) or a slope: graphics
        jp .graph
.wide:  ld a,(gw)
        ld e,c
        ld d,0
        ld hl,gcols
        add hl,de
        ld de,gink
        ld c,a
        ld b,0
        ldir                    ; gink = ink columns
.mg:    ld a,(conv_gfx)         ; widest result: 6 dots for graphics, 5 for text
        add a,5
        ld b,a
        ld a,(gw)
        cp b
        jr z,.placed
        jr c,.lt5
        call best_merge         ; width > 5: merge the cheapest pair, nearest the centre
        jr .dom
.lt5:   cp 4
        jr nz,.placed
        ld hl,gink + 1          ; 4 wide with a 2-dot stem (I, 1): merge the middle pair
        ld a,(hl)
        inc hl
        cp (hl)
        jr nz,.placed
        call popcount
        cp 6
        jr c,.placed
        ld a,1
.dom:   call do_merge           ; A = index of the left column of the pair
        jr .mg
.placed:
        ld hl,gdc               ; destination columns
        ld de,gdc + 1
        ld bc,5
        ld (hl),0
        ldir
        ld a,(gw)
        cp 5
        ld e,0
        jr z,.off
        ld e,a                  ; offset = (6 - w) / 2
        ld a,6
        sub e
        srl a
        ld e,a
.off:   ld d,0
        ld hl,gdc
        add hl,de
        ex de,hl
        ld hl,gink
        ld a,(gw)
        ld c,a
        ld b,0
        ldir
        pop de                  ; destination rows
        ld b,8
.rw:    ld ix,gdc
        ld c,0
        push bc
        ld b,6
.rc:    srl (ix+0)
        rl c
        inc ix
        djnz .rc
        sla c
        sla c
        ld a,c
        pop bc
        ld (de),a
        inc de
        djnz .rw
        ret

popcount:                       ; A = bits set in A (clobbers B C)
        ld b,8
        ld c,0
.l:     rrca
        jr nc,.n
        inc c
.n:     djnz .l
        ld a,c
        ret

best_merge:                     ; returns A = index i of the pair (i, i+1) with the lowest cost: popcount(xor) * 16 + |2i+1-(w-1)|, first one wins
        ld a,0xFF
        ld (gbest),a
        xor a
        ld (gbesti),a
        ld d,0                  ; i
.bl:    ld hl,gink
        ld e,d
        push de
        ld e,d
        ld d,0
        add hl,de
        pop de
        ld a,(hl)
        inc hl
        xor (hl)
        call popcount
        add a,a
        add a,a
        add a,a
        add a,a                 ; * 16
        ld c,a
        ld a,d                  ; |2i+1-(w-1)|
        add a,a
        inc a
        ld b,a
        ld a,(gw)
        dec a
        ld e,a
        ld a,b
        sub e
        jr nc,.ab
        neg
.ab:    add a,c
        ld hl,gbest
        cp (hl)
        jr nc,.nb
        ld (hl),a
        ld a,d
        ld (gbesti),a
.nb:    inc d
        ld a,(gw)
        dec a
        cp d
        jr nz,.bl
        ld a,(gbesti)
        ret

do_merge:                       ; A = i: gink[i] |= gink[i+1], the rest moves down, width - 1
        ld e,a
        ld d,0
        ld hl,gink
        add hl,de
        ld a,(hl)
        inc hl
        or (hl)
        dec hl
        ld (hl),a
        inc hl                  ; HL -> gink[i+1]
        ld a,(gw)
        dec a                   ; new width
        ld (gw),a
        sub e                   ; entries to move down: new width - i - 1  = (w-1) - i - ... (gink[i+2..w-1])
        dec a
        ret z
        ret c
        ld c,a
        ld b,0
        push hl
        pop de                  ; DE = gink[i+1]
        inc hl                  ; HL = gink[i+2]
        ldir
        ret

; chr_update: rebuild the flagged 6x8 glyphs, then queue the cells showing any of them with ONE pass over the screen
; wave_step: the title logo glyph $84 changed: its cells are queued in 10 groups of 4 columns, one group per frame sync from the left (a wave), so that a step of the animation
; costs about a tenth of the cells per frame (a sync stays within one video frame: the title loop keeps an even rhythm) instead of all 103 at once
wave_step:
        ld a,(wave_cnt)
        or a
        jr nz,.go
        ld a,(wave_req)
        or a
        ret z
        xor a
        ld (wave_req),a
        ld a,10
        ld (wave_cnt),a
.go:    ld hl,wave_cnt
        ld a,10
        sub (hl)                ; group 0..9
        dec (hl)
        add a,a
        add a,a                 ; first column
        ld e,a
        ld d,0
        ld hl,SCR
        add hl,de
        ld b,25
.row:   push bc
        push hl
        ld b,4
.col:   ld a,(hl)
        cp 0x84
        jr nz,.n
        push bc
        push hl
        call dirty_hl
        pop hl
        pop bc
.n:     inc hl
        djnz .col
        pop hl
        ld de,40
        add hl,de
        pop bc
        djnz .row
        ret

; gc_clear: forget the cached cell lists (a screen was loaded)
gc_clear:
        ld hl,GCID
        ld de,GCID + 1
        ld bc,3
        ld (hl),0xFF
        ldir
        xor a
        ld (gc_busy),a
        ld (gc_rr),a
        jp lz_reset

; lz_reset: level H (LASERS): the animated bar glyphs get pseudo glyph codes $E0..$E7, one per shape (their images stay in the atlas); forget the shapes
lz_cols: db 7,15,24,32          ; level H: the columns of the four laser bars
lz_reset:
        ld a,(curlevel)
        cp 7
        ld a,0
        jr nz,.n
        inc a
.n:     ld (lz_on),a
        xor a
        ld (lz_cnt),a
        ld a,0x91
        ld (lz_cur),a
        inc a
        ld (lz_cur + 1),a
        inc a
        ld (lz_cur + 2),a
        ld a,0xE0
        ld b,8
.i:     push af
        push bc
        call atlas_inval
        pop bc
        pop af
        inc a
        djnz .i
        ret

; lz_conv: glyph chr_cur ($91..$93) of level H was redefined: find its shape among the known ones (or convert it into a new pseudo glyph), CH6[glyph] <- that image, the cells are
; drawn with the pseudo glyph (draw_cell).  NC = done, C = the table is full (the caller converts as usual)
lz_conv:
        ld a,(chr_cur)
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,CHR
        add hl,de
        ld (cc_src),hl
        ld a,(lz_cnt)
        or a
        jr z,.miss
        ld b,a
        ld de,LZSRC
        ld c,0
.f:     ld hl,(cc_src)
        push de
        push bc
        ld b,8
.c:     ld a,(de)
        cp (hl)
        jr nz,.d
        inc de
        inc hl
        djnz .c
        pop bc
        pop de
        ld a,c
        jr .have
.d:     pop bc
        pop de
        ld hl,8
        add hl,de
        ex de,hl
        inc c
        djnz .f
.miss:  ld a,(lz_cnt)
        cp 8
        jr c,.add
        scf
        ret
.add:   ld (lz_k),a
        inc a
        ld (lz_cnt),a
        ld a,(lz_k)
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,LZSRC
        add hl,de
        ex de,hl
        ld hl,(cc_src)
        ld bc,8
        ldir                    ; remember the shape
        ld a,(lz_k)
        add a,0xE0
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,CH6
        add hl,de
        ex de,hl
        ld hl,(cc_src)
        call conv_glyph         ; the image of the new pseudo glyph
        ld a,(lz_k)
.have:  ld (lz_k),a
        add a,0xE0
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,CH6
        add hl,de
        push hl
        ld a,(chr_cur)
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,CH6
        add hl,de
        ex de,hl
        pop hl
        ld bc,8
        ldir                    ; CH6[glyph] = the image (collision and the plain draw path read it)
        ld a,(chr_cur)
        sub 0x91
        ld e,a
        ld d,0
        ld hl,lz_cur
        add hl,de
        ld a,(lz_k)
        add a,0xE0
        ld (hl),a
        or a
        ret

; gc_cells: A = glyph whose image changed: queue the cells that show it.  The cells of up to 4 glyphs are listed (6 cells each, GCID / GCN / GCL); a list stays valid until the
; screen gets a write of that glyph (gc_inval in dirty_hl, which is cheap), so an animation of a glyph with few cells does not search the whole screen at every step.
gc_cells:
        ld c,a
        ld a,(lz_on)            ; level H (LASERS): the bars ($91..$93) only ever stand in four columns: look there (once for all three glyphs) instead of at the whole screen
        or a
        jr z,.nlz
        ld a,c
        sub 0x91
        cp 3
        jr nc,.nlz
        ld a,(lz_done)
        or a
        ret nz
        inc a
        ld (lz_done),a
        ld (gc_busy),a
        ld de,lz_cols
        ld b,4
.lc:    ld a,(de)
        inc de
        push de
        push bc
        ld l,a
        ld h,0
        ld de,SCR
        add hl,de
        ld b,25
.lr:    ld a,(hl)
        ld e,a
        sub 0x91
        cp 3
        jr nc,.ln
        ld d,CHRFLAG >> 8       ; only the cells of the bar glyphs that changed
        ld a,(de)
        or a
        jr z,.ln
        push hl
        push bc
        call dirty_hl
        pop bc
        pop hl
.ln:    ld de,40
        add hl,de
        djnz .lr
        pop bc
        pop de
        djnz .lc
        xor a
        ld (gc_busy),a
        ret
.nlz:   ld a,1
        ld (gc_busy),a
        ld hl,GCID
        ld b,0
.f:     ld a,(hl)
        cp c
        jr z,.hit
        inc hl
        inc b
        ld a,b
        cp 4
        jr c,.f
        ld hl,GCID              ; not cached: a free entry or the next one
        ld b,0
.mf:    ld a,(hl)
        cp 0xFF
        jr z,.set
        inc hl
        inc b
        ld a,b
        cp 4
        jr c,.mf
        ld a,(gc_rr)
        ld b,a
        inc a
        and 3
        ld (gc_rr),a
        ld hl,GCID
        ld e,b
        ld d,0
        add hl,de
.set:   ld (hl),c
        jr .scan
.hit:   ld a,b                  ; cached: valid list?
        add a,GCN & 0xFF
        ld l,a
        ld h,GCN >> 8
        ld a,(hl)
        cp 0xFE
        jr nc,.scan             ; stale (0FFh) or too many cells (0FEh): search the screen
        or a
        jr z,.done
        ld e,a                  ; n cells of the list
        ld a,b
        add a,a
        add a,b
        add a,a
        add a,a                 ; 12 * entry
        add a,GCL & 0xFF
        ld l,a
        ld h,GCL >> 8
.q:     ld c,(hl)
        inc hl
        ld b,(hl)
        inc hl
        push hl
        push de
        ld hl,SCR
        add hl,bc
        call dirty_hl
        pop de
        pop hl
        dec e
        jr nz,.q
.done:  xor a
        ld (gc_busy),a
        ret
.scan:  ld a,b                  ; B = entry: search the screen and record the cells
        ld e,a
        ld d,0
        ld ix,GCN
        add ix,de
        ld a,b
        add a,a
        add a,b
        add a,a
        add a,a
        ld e,a
        ld iy,GCL
        add iy,de
        ld (ix+0),0
        ld hl,SCR
        ld bc,1000
.cp:    ld a,(ix-4)             ; GCID of the entry
        cpir
        jr nz,.done
        push bc
        push hl
        dec hl                  ; the cell
        ld a,(ix+0)
        cp 6
        jr nc,.over
        push hl
        ld de,-SCR
        add hl,de               ; its offset
        ex de,hl
        ld a,(ix+0)
        add a,a
        ld c,a
        ld b,0
        push iy
        pop hl
        add hl,bc
        ld (hl),e
        inc hl
        ld (hl),d
        inc (ix+0)
        pop hl
        jr .nq
.over:  ld (ix+0),0xFE
.nq:    call dirty_hl
        pop hl
        pop bc
        ld a,b
        or c
        jr nz,.cp
        jr .done

chr_cur         equ tmp0 + 8
chr_update:
        xor a
        ld (lz_done),a
        ld (chr_any),a
        ld (chr_found),a
        ld a,(chr_ovf)
        or a
        jr nz,.full
        ld a,(chr_n)            ; the flagged glyphs are in CHRLIST
        or a
        ret z
        ld hl,CHRLIST           ; the barrier glyph ($67) animates at half speed: every second change is dropped (that is half the redraws)
        ld a,(chr_n)
        ld b,a
        ld a,0x67
.fb:    cp (hl)
        jr z,.bar
        inc hl
        djnz .fb
        jr .nobar
.bar:   ld a,(gate_on)         ; the barrier sprites follow every step
        or a
        jr nz,.nobar
        ld a,(bar_tog)
        xor 1
        ld (bar_tog),a
        jr z,.nobar
        xor a
        ld (CHRFLAG + 0x67),a
        ld a,(chr_n)
        dec a
        ld (chr_n),a
        ld e,a
        ld d,0
        push hl
        ld hl,CHRLIST
        add hl,de
        ld a,(hl)               ; the last entry takes the place of the dropped one
        pop hl
        ld (hl),a
        ld a,(chr_n)
        or a
        ret z
.nobar: ld a,(chr_n)
        ld (chr_found),a
        ld a,(CHRLIST)
        ld (chr_one),a
        xor a
        ld (chr_li),a
.lp:    ld a,(chr_li)
        ld e,a
        ld d,0
        ld hl,CHRLIST
        add hl,de
        ld a,(hl)
        ld (chr_cur),a
        call chr_conv_one
        ld a,(chr_li)
        inc a
        ld (chr_li),a
        ld hl,chr_n
        cp (hl)
        jr nz,.lp
        jr .scan
.full:  xor a                   ; more than 15 glyphs changed: look at all the flags
        ld (chr_cur),a
.g:     ld a,(chr_cur)
        ld l,a
        ld h,CHRFLAG >> 8
        ld a,(hl)
        or a
        jr z,.next
        ld a,(chr_found)
        or a
        jr nz,.nf
        ld a,(chr_cur)
        ld (chr_one),a
.nf:    ld a,(chr_found)
        inc a
        ld (chr_found),a
        call chr_conv_one
.next:  ld a,(chr_cur)
        inc a
        ld (chr_cur),a
        jr nz,.g
        ld a,(chr_found)
        or a
        jr nz,.scan
        jr .fin
.scan:  ld a,(chr_ovf)           ; queue the cells showing the changed glyphs
        or a
        jr nz,.manyall
        ld a,(chr_n)
        cp 5
        jr nc,.manyall
        or a
        jr z,.fin
        ld b,a
        ld hl,CHRLIST
.gl:    ld a,(hl)
        cp 0x84
        jr nz,.g1
        ld a,1                  ; the title logo (103 cells): redrawn as a wave over the next frames (wave_step)
        ld (wave_req),a
        jr .gn
.g1:    cp 0x67
        jr nz,.gc
        ld a,(gate_on)
        or a
        ld a,0x67
        jr nz,.gn               ; shown by sprites: no cells to redraw
.gc:    push hl
        push bc
        call gc_cells           ; a few glyphs (an animation): their cells from the cache (or one search of the screen)
        pop bc
        pop hl
.gn:    inc hl
        djnz .gl
        jr .fin
.manyall: ld hl,SCR             ; many glyphs: ONE pass over the screen
.many:  ld d,CHRFLAG >> 8      ; several glyphs: one pass over the screen, 4 cells per round (this is the hot loop of levels with several animated glyphs)
        ld b,250
.s4:    ld e,(hl)
        inc hl
        ld a,(de)
        or a
        call nz,.hit
        ld e,(hl)
        inc hl
        ld a,(de)
        or a
        call nz,.hit
        ld e,(hl)
        inc hl
        ld a,(de)
        or a
        call nz,.hit
        ld e,(hl)
        inc hl
        ld a,(de)
        or a
        call nz,.hit
        djnz .s4
        jr .fin
.hit:   push bc
        push de
        push hl
        dec hl
        call dirty_hl
        pop hl
        pop de
        pop bc
        ret
.fin:   ld a,(chr_ovf)          ; forget the flags
        or a
        jr nz,.clr256
        ld a,(chr_n)
        or a
        jr z,.done
        ld b,a
        ld hl,CHRLIST
        ld d,CHRFLAG >> 8
.cl:    ld e,(hl)
        xor a
        ld (de),a
        inc hl
        djnz .cl
        jr .done
.clr256: ld hl,CHRFLAG
        ld de,CHRFLAG + 1
        ld bc,255
        ld (hl),0
        ldir
.done:  xor a
        ld (chr_n),a
        ld (chr_ovf),a
        ret

chr_conv_one:                   ; convert glyph chr_cur
        ld a,(chr_cur)
        cp 0x67
        jr nz,.ng
        ld a,1
        ld (gate_dirty),a
.ng:    ld a,(lz_on)
        or a
        jr z,.std
        ld a,(chr_cur)
        sub 0x91
        cp 3
        jr nc,.std
        call lz_conv
        ret nc
        ld a,(chr_cur)          ; (table full: the glyph is drawn as itself again)
        sub 0x91
        ld e,a
        ld d,0
        ld hl,lz_cur
        add hl,de
        ld a,(chr_cur)
        ld (hl),a
.std:   ld a,(chr_cur)          ; DE = glyph * 8
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ex de,hl
        ld hl,CHR
        add hl,de
        push hl
        ld hl,CH6
        add hl,de
        ex de,hl
        pop hl
        ld a,(chr_cur)
        cp 0xE0
        sbc a,a
        cpl
        and 1
        ld (conv_gfx),a        ; codes $E0..$FF: graphics
        call conv_cached
        xor a
        ld (conv_gfx),a
        ld a,(chr_cur)
        call ovr_one
        ld a,(chr_cur)
        jp atlas_inval

; ovr_one: A = glyph code: when a hand drawn 6 dot image exists for it (ovr_tab), it replaces the converted one in CH6
ovr_one:
        ld hl,ovr_tab
        ld b,OVR_N
.l:     cp (hl)
        jr z,.hit
        ld de,9
        add hl,de
        djnz .l
        ret
.hit:   inc hl
        push hl
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,CH6
        add hl,de
        ex de,hl
        pop hl
        ld bc,8
        ldir
        ret

; conv_cached: HL = source glyph (8 rows), DE = destination: conv_glyph with a small cache of recent conversions (animated glyphs alternate between a few shapes)
conv_cached:
        ld a,(conv_gfx)         ; graphics are converted by another rule: not through the cache (keyed by the shape only)
        or a
        jp nz,conv_glyph
        ld (cc_src),hl
        ld (cc_dst),de
        ld ix,CCACHE
        ld b,CC_N
.l:     ld hl,(cc_src)
        push ix
        pop de
        ld c,8
.c:     ld a,(de)
        cp (hl)
        jr nz,.n
        inc de
        inc hl
        dec c
        jr nz,.c
        ex de,hl                ; hit: DE was left on the cached result
        ld de,(cc_dst)
        ld bc,8
        ldir
        ret
.n:     ld de,16
        add ix,de
        djnz .l
        ld hl,(cc_src)          ; miss: convert and remember
        ld de,(cc_dst)
        call conv_glyph
        ld a,(cc_next)
        ld ix,CCACHE
        ld de,16
        or a
.m:     jr z,.mi
        add ix,de
        dec a
        jr .m
.mi:    ld hl,(cc_src)
        push ix
        pop de
        ld bc,8
        ldir
        ld hl,(cc_dst)
        ld bc,8
        ldir
        ld a,(cc_next)
        inc a
        cp CC_N
        jr c,.nw
        xor a
.nw:    ld (cc_next),a
        ret

; ------------------------------------------------------------------------------------------------ loader
; k_load handler: the engine asks for files by name (k_setnam).  Level modules go to SCR / COL / LVP, the lazily mapped resources need nothing here.
load_file:
        ld hl,(name_ptr)
        ld a,(name_len)
        ld b,a
        ld de,tmp0
        ld c,0
.cp:    ld a,b
        or a
        jr z,.cd
        push bc
        push de
        call mapp               ; the name lives in the ROM image or in an EMB cell
        pop de
        pop bc
        ld a,(hl)
        ld (de),a
        inc de
        ld hl,(name_ptr)
        inc hl
        ld (name_ptr),hl
        dec b
        jr .cp
.cd:    ; tmp0 = file name (up to 10 chars)
        ld hl,tmp0
        ld a,(hl)
        cp 'S'
        jr z,.spr
        cp 'T'
        jr nz,.other
        ld de,s_mod
        ld b,9
        push hl
.m:     ld a,(de)
        cp (hl)
        jr nz,.nm
        inc de
        inc hl
        djnz .m
        ld a,(hl)               ; level letter
        pop hl
        sub 'A'
        jp load_level
.nm:    pop hl
.other: ld a,(tmp0)
        cp 'D'
        call z,demo_load
        ld a,(tmp0)
        cp 'H'
        call z,hs_load                  ; HISCORES/TAXI: the saved table from the cartridge SRAM (if there is one)
        xor a
        ld (pages_arm),a
        ret
.spr:   ld de,s_spr             ; "SPRITES/x": the level sprite set (hazards) for the pointers $80+
        ld b,8
        push hl
.sm:    ld a,(de)
        cp (hl)
        jr nz,.sn
        inc de
        inc hl
        djnz .sm
        ld a,(hl)
        pop hl
        ld c,a
        ld a,(cheat_on)
        or a
        ld a,c
        jr z,.sfs
        ld a,(curlevel)         ; level cheat: the set of the cheated level
        add a,'A'
.sfs:   call spr_lookup
        xor a
        ret
.sn:    pop hl
        jr .other
; spr_lookup: A = level letter -> spr_set (1..10 = index in spr_sets, 0 = none), the sprite slots reload their frames
spr_lookup:
        ld hl,spr_sets
        ld b,10
        ld c,1
.sf:    cp (hl)
        jr z,.sfound
        inc hl
        inc c
        djnz .sf
        ld c,0
.sfound:
        ld a,c
        ld (spr_set),a
        ld hl,0                 ; hzbase: the level's row of the hazard pointer map (0 = none)
        or a
        jr z,.hb
        dec a
        ld l,a
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,hazmap
        add hl,de
.hb:    ld (hzbase),hl
        ld hl,SKEY              ; force the explosion slots to reload their frames
        ld de,SKEY + 1
        ld bc,15
        ld (hl),0
        ldir
        ld a,(spr_set)
        or a
        ret z
        dec a
        add a,a
        add a,a
        ld e,a
        ld d,0
        ld hl,setpat            ; the hazard patterns of the set -> pattern numbers SPR_HZ0..
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld b,(hl)
        ex de,hl
        ld c,SPR_HZ0
        jp spr_load_pats
; ---- high scores in the SRAM of an FM-PAC (the KonamiSCC mapper has none).  Every slot (secondary slots too) is searched for an FM-PAC ("PAC2OPLL" at 4018h);
; its SRAM (4000h-5FFFh, opened by 4Dh / 69h at 5FFEh / 5FFFh) is read with the BIOS RDSLT / WRSLT (page 1 is our core).  Our record: 'TXH1', the 250 byte table
; (C64 $4A89, EMB4), checksum = 255 bytes at the start of a 256 byte block (blocks 1..31; block 0 holds the "PAC2 BACKUP DATA" header).  A record is found by
; its signature and checksum; the SAVE overwrites it, else it takes the first block that is completely blank (FFh): the data of other programs is never touched.
RDSLT   equ 0x000C
WRSLT   equ 0x0014
EXPTBL  equ 0xFCC1
hs_sig: db "TXH1"
pac_id: db "PAC2OPLL"
hs_sum:                         ; C = checksum of the table in DQ + 4
        ld hl,DQ + 4
        ld b,250
        ld c,0x5A
.s:     ld a,(hl)
        xor c
        rlca
        ld c,a
        inc hl
        djnz .s
        ret

; pac_foreach: HL = routine, called with A = slot (also in pac_try) for every FM-PAC found; it returns CY to stop the search.  Returns CY when stopped.
pac_foreach:
        ld (pac_cb),hl
        ld b,0
.p:     ld hl,EXPTBL
        ld e,b
        ld d,0
        add hl,de
        ld a,(hl)
        and 0x80
        jr nz,.exp
        ld a,b
        call .t
        ret c
        jr .nx
.exp:   ld c,0
.s:     ld a,c
        add a,a
        add a,a
        or b
        or 0x80
        call .t
        ret c
        inc c
        ld a,c
        cp 4
        jr nz,.s
.nx:    inc b
        ld a,b
        cp 4
        jr nz,.p
        or a
        ret
.t:     push bc                         ; A = slot: an FM-PAC?
        ld (pac_try),a
        ld hl,pac_id
        ld de,0x4018
        ld b,8
.cl:    push bc
        push hl
        push de
        ld a,(pac_try)
        ex de,hl
        call RDSLT
        pop de
        pop hl
        pop bc
        cp (hl)
        jr nz,.no
        inc hl
        inc de
        djnz .cl
        ld a,(pac_try)
        ld hl,(pac_cb)
        call jp_hl                      ; (the routine keeps BC on the stack above)
        pop bc
        ret
.no:    pop bc
        or a
        ret

; pac_rd: A = slot (pac_try), HL = address -> A (BC, DE kept)
pac_rd: push bc
        push de
        ld a,(pac_try)
        call RDSLT
        pop de
        pop bc
        ret
; pac_wr: HL = address, E = data (pac_try = slot).  BC, DE, HL kept.
pac_wr: push bc
        push de
        push hl
        ld a,(pac_try)
        call WRSLT
        pop hl
        pop de
        pop bc
        ret
pac_open:                       ; the SRAM into 4000h-5FFFh of the slot pac_try
        ld hl,0x5FFE
        ld e,0x4D
        call pac_wr
        ld hl,0x5FFF
        ld e,0x69
        jp pac_wr
pac_close:
        ld hl,0x5FFE
        ld e,0
        jp pac_wr
; pac_addr: HL = 4000h + 256 * block (pac_blk) + offset in DE
pac_addr:
        ld a,(pac_blk)
        add a,0x40
        ld h,a
        ld l,0
        add hl,de
        ret

hs_load:                        ; the saved table from the FM-PAC (if there is one) -> EMB4
        ld a,0xFF
        ld (pac_slot),a
        ld (pac_off),a
        ld hl,pac_cb_load
        call pac_foreach
        ret
pac_cb_load:
        call pac_open
        ld a,1
        ld (pac_blk),a
.b:     ld de,0                         ; the signature
        ld hl,hs_sig
        ld b,4
.c:     push bc
        push hl
        push de
        call pac_addr
        call pac_rd
        pop de
        pop hl
        pop bc
        cp (hl)
        jr nz,.nx
        inc hl
        inc de
        djnz .c
        ld hl,DQ                        ; a record: read it, check the checksum
        ld de,0
        ld b,255
.r:     push bc
        push hl
        push de
        call pac_addr
        call pac_rd
        pop de
        pop hl
        pop bc
        ld (hl),a
        inc hl
        inc de
        djnz .r
        call hs_sum
        ld a,(DQ + 254)
        cp c
        jr nz,.nx
        ld hl,DQ + 4
        ld de,EMB4
        ld bc,250
        ldir
        ld a,(pac_try)
        ld (pac_slot),a
        ld a,(pac_blk)
        ld (pac_off),a
        call pac_close
        scf                             ; found: stop
        ret
.nx:    ld a,(pac_blk)
        inc a
        ld (pac_blk),a
        cp 31                           ; blocks 1..30: the SRAM is 1FFEh bytes, 5FFEh / 5FFFh are the lock registers (a 255 byte record in block 31 would reach 5FFEh)
        jr nz,.b
        call pac_close
        or a
        ret

save_file:                      ; the engine's SAVE: only "@:HISCORES/TAXI" is kept
        ld hl,(name_ptr)
        inc hl
        inc hl
        ld a,(hl)
        cp 'H'
        ret nz
        ld hl,hs_sig                    ; the record in DQ
        ld de,DQ
        ld bc,4
        ldir
        ld hl,EMB4
        ld bc,250
        ldir
        call hs_sum
        ld a,c
        ld (DQ + 254),a
        ld a,(hs_erase)                 ; F5 on the instructions screen: erase our records instead of saving
        or a
        ld hl,pac_cb_save
        jr z,.sv
        xor a
        ld (hs_erase),a
        ld a,0xFF
        ld (pac_slot),a                 ; the next save searches for a place again
        ld (pac_off),a
        ld hl,pac_cb_erase
.sv:    jp pac_foreach
pac_cb_erase:                           ; every block with our signature -> 256 bytes of FFh (blank); never stops (all FM-PACs)
        call pac_open
        ld a,1
        ld (pac_blk),a
.e1:    ld de,0
        ld hl,hs_sig
        ld b,4
.e2:    push bc
        push hl
        push de
        call pac_addr
        call pac_rd
        pop de
        pop hl
        pop bc
        cp (hl)
        jr nz,.e4
        inc hl
        inc de
        djnz .e2
        ld de,0                         ; ours: blank it
        ld b,0
.e3:    push bc
        push de
        call pac_addr
        ld e,0xFF
        call pac_wr
        pop de
        pop bc
        inc de
        djnz .e3
.e4:    ld a,(pac_blk)
        inc a
        ld (pac_blk),a
        cp 31
        jr nz,.e1
        call pac_close
        or a
        ret
pac_cb_save:
        call pac_open
        ld a,(pac_try)                  ; the record was loaded from this FM-PAC: its block
        ld hl,pac_slot
        cp (hl)
        jr nz,.scan
        ld a,(pac_off)
        cp 0xFF
        jr z,.scan
        ld (pac_blk),a
        jr .write
.scan:  ld a,1                          ; the first block with our signature, else the first blank one
        ld (pac_blk),a
.s1:    ld de,0
        ld hl,hs_sig
        ld b,4
.s2:    push bc
        push hl
        push de
        call pac_addr
        call pac_rd
        pop de
        pop hl
        pop bc
        cp (hl)
        jr nz,.s3
        inc hl
        inc de
        djnz .s2
        jr .write                       ; our record: overwrite
.s3:    ld a,(pac_blk)
        inc a
        ld (pac_blk),a
        cp 31
        jr nz,.s1
        ld a,1                          ; no record: a completely blank block (256 bytes of FFh)
        ld (pac_blk),a
.f1:    ld de,0
        ld b,0                          ; the whole 256 byte block must be FFh (B = 0: 256 times)
.f2:    push bc
        push de
        call pac_addr
        call pac_rd
        pop de
        pop bc
        cp 0xFF
        jr nz,.f3
        inc de
        djnz .f2
        jr .write
.f3:    ld a,(pac_blk)
        inc a
        ld (pac_blk),a
        cp 31
        jr nz,.f1
        call pac_close                  ; no room in this FM-PAC: try the next one
        or a
        ret
.write: ld hl,DQ
        ld de,0
        ld b,255
.w:     push bc
        push hl
        push de
        ld a,(hl)
        ld c,a
        call pac_addr
        ld e,c
        call pac_wr
        pop de
        pop hl
        pop bc
        inc hl
        inc de
        djnz .w
        call pac_close
        scf                             ; saved: stop
        ret

s_spr:  db "SPRITES/"
s_mod:  db "TAXI/MOD/"

; cheat_lv: A = level from the engine; returns the level of the held CTRL + letter key (A..Y = 0..24) if there is one, else A unchanged
cheat_lv:
        push bc
        push de
        ld e,a
        xor a
        ld (cheat_on),a
        ld (cheat_end),a
        in a,(0xAA)             ; only with CTRL held (keyboard row 6 bit 1; players map the joystick buttons to Z, X, C ...)
        and 0xF0
        or 6
        out (0xAA),a
        in a,(0xA9)
        bit 1,a
        jr nz,.out
        ld b,2                  ; keyboard rows 2..5 hold the letters: row 2 bit6/7 = A,B, row 3 bit0..7 = C..J, row 4 = K..R, row 5 = S..Z
.row:   in a,(0xAA)
        and 0xF0
        or b
        out (0xAA),a
        in a,(0xA9)
        cpl
        ld c,a
        or a
        jr nz,.hit
.nx:    inc b
        ld a,b
        cp 6
        jr nz,.row
.out:   ld a,e
        pop de
        pop bc
        ret
.hit:   ld d,0                  ; D = number of the lowest pressed bit
.bit:   srl c
        jr c,.got
        inc d
        jr .bit
.got:   ld a,b
        sub 2                   ; row 2: A = bit 6 (-6), 3: +2, 4: +10, 5: +18
        add a,a
        add a,a
        add a,a                 ; 8 * (row - 2)
        add a,d
        sub 6                   ; row 2 bit d -> d - 6, row 3 -> d + 2 ...
        cp 25
        jr z,.ending            ; CTRL + Z
        jr nc,.nx               ; not a letter A..Y (other keys of the row)
        ld e,a
        ld a,1
        ld (cheat_on),a         ; the level sprite set (SPRITES/x) of the engine's own level is wrong now: spr_lookup uses curlevel
        jr .out

.ending:                        ; the unused cheat CTRL + Z: the ending; the main loop of the engine (patch at $5F40) jumps to its level exit dispatch with the level counter 25 and game mode 4
        ld a,1
        ld (cheat_end),a
        ld a,e
        pop de
        pop bc
        ret

; load_level: A = level index 0..24: decompress screen codes -> SCR, color dump -> COL, params + hook module block -> LVP
load_level:
        cp 25
        ret nc
        push af
        call gc_clear
        pop af
        call cheat_lv           ; test cheat: CTRL + a letter key A..Y held while a level loads selects that level
        push af
        xor a
        ld (logo_col),a         ; no title logo any more
        call logo_restore
        pop af
        ld (curlevel),a
        push af
        call lz_reset
        pop af
        ld e,a
        ld a,(cheat_on)
        or a
        jr z,.nocheat
        ld a,e
        add a,'A'
        push de                 ; spr_lookup clobbers DE: E = level index is used below
        call spr_lookup
        pop de
.nocheat:
        xor a
        ld (anim_pal),a
        ld a,e
        ld c,1                  ; background collision: the taxi only, except in levels F and P whose hooks look at the bits of the slots 3..7
        cp 5
        jr z,.sball
        cp 15
        jr nz,.sbset
.sball: ld c,0xF9                ; the taxi (bit 0) and the hazards of the slots 3..7 (the hooks of F and P look at those bits only, not at the passenger / slot 2)
.sbset: ld a,c
        ld (cv_sbm),a
        ld a,e
        ld c,0                  ; page mode levels: TELEPORTS ($67, 4 frames per cycle) and ELECTROIDS (conveyor $7C, 8 steps per cycle)
        cp 22
        jr nz,.nw
        ld hl,0x6700 + 3
        ld de,0
        inc c
        jr .arm
.nw:    cp 1
        jr nz,.arm
        ld hl,0x7C00 + 6
        ld de,24
        inc c
        ld a,1
        ld (anim_pal),a
.arm:   ld a,c
        ld (pages_arm),a
        or a
        jr z,.noarm
        ld a,h
        ld (anim_g),a
        ld a,l
        ld (pg_period),a
        ld a,e
        ld (anim_tab),a
.noarm: ld a,(curlevel)
        ld e,a
        ld d,0
        ld l,a
        ld h,0
        add hl,hl
        add hl,de               ; HL = 3 * level
        ld de,LEVEL_DIR
        add hl,de
        ld de,tmp0
        ld bc,3
        ld a,BANK_LEVELS
        call bank_ldir
        ld a,(tmp0)             ; bank
        ld hl,(tmp0 + 1)        ; stream address
        ld de,FBUF              ; the engine copies the level from C64 $7530.. (= FBUF, see maptab) to the screen itself: screen codes + colours (2000 bytes, one stream)
        call lz_decode
        ld a,(tmp0)
        ld de,LVP               ; params + hook module
        call lz_decode
        ; hook routine addresses: HOOKS bank table (2 bytes per level -> 6 words)
        ld a,(curlevel)
        ld l,a
        ld h,0
        add hl,hl
        ld de,0x8000            ; HOOKTAB
        add hl,de
        ld de,tmp0
        ld bc,2
        ld a,BANK_HOOKS
        call bank_ldir
        ld hl,(tmp0)
        ld de,hookram
        ld bc,12
        ld a,BANK_HOOKS
        call bank_ldir
        ld a,0xFF
        ld (fbuf_id),a          ; FBUF holds a level now: the title / logo must be reloaded when they are needed again
        xor a
        ret

; file_map: A = high byte of a C64 address in a lazily loaded file area (title $90-$97, logo $C6-$CD, ending $17-$1F, demo $09-$0B) -> A = high byte of its RAM copy.
; The file is loaded into FBUF when another one is there (the ending: the last page, $1F, is in the page of DQ; the demo is put there by load_file).
file_map:
        ld b,a
        ld c,2                  ; C = file id, D = first page of the area
        ld d,0xC6
        cp 0xA0
        jr nc,.have
        ld c,1
        ld d,0x90
        cp 0x90
        jr nc,.have
        ld c,5
        ld d,9
        cp 0x0C
        jr c,.have
        ld c,4
        ld d,0x17
.have:  ld a,(fbuf_id)
        cp c
        jr z,.ok
        ld a,c
        ld (fbuf_id),a
        push bc
        push de
        cp 5
        jr z,.dm
        call file_load
        jr .dn
.dm:    call demo_fetch         ; the demo recording is copied into FBUF when the engine first reads it (FBUF holds the level until the engine has copied it)
.dn:    pop de
        pop bc
.ok:    ld a,b
        sub d
        add a,FBUF_H
        ld e,a
        ld a,c
        cp 4
        ld a,e
        ret nz
        ld a,b
        cp 0x1F
        ld a,e
        ret nz
        ld a,DQ >> 8
        ret

; dir_get: A = file id -> HL = source (bank DATA0), BC = length
dir_get:
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        ld de,DATA_DIR
        add hl,de
        ld de,tmp0 + 12
        ld bc,4
        ld a,BANK_DATA0
        call bank_ldir
        ld bc,(tmp0 + 14)
        ld hl,(tmp0 + 12)
        ret

; file_load: A = file id (1 title, 2 logo, 4 ending): copy the resource into FBUF (the C64 address range of the file is mapped onto FBUF by mapp)
file_load:
        push af
        call dir_get
        pop af
        ld de,FBUF
        cp 4
        jr z,.end
        cp 1
        jr nz,.go
        ld de,FBUF + 0x24       ; the title file loads at C64 $9024
.go:    ld a,BANK_DATA0
        jp lz_decode
.end:   ld de,FBUF + 0x70       ; the ending loads at $1770: pages $17..$1E are FBUF (the file starts at +$70), page $1F (255 bytes) is DQ, directly behind FBUF: one stream fills both
        ld a,BANK_DATA0
        call lz_decode
        ld a,1                  ; DQ holds the end of the ending now: the dirty queue is switched off (always full -> the bitmap path)
        ld (dq_full),a
        ld a,DQ_SIZE
        ld (dq_n),a
        ret

; end_init: the first 16 bytes of the ending ($1770, read directly by the engine) and the demo ($0900) live in LD1 / LD0
end_init:
        ld hl,DATA_HEADS        ; the raw first 16 bytes of the ending
        ld de,LD1
        ld bc,16
        ld a,BANK_DATA0
        jp bank_ldir

; demo_load: 'DEMO/x' (x = H M S T): the recording goes to $0902 (FBUF + 2, pages $09-$0B) and its first bytes to LD0
demo_load:
        ld a,(tmp0 + 5)
        ld hl,demo_ids
        ld b,4
        ld c,5
.f:     cp (hl)
        jr z,.found
        inc hl
        inc c
        djnz .f
        ret
.found: ld a,c
        ld (demo_pend),a
        ld a,c                  ; the raw first bytes now (the engine reads them directly), the rest when the demo is read (demo_fetch): HEADS + 16 * (id - 4)
        sub 4
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,DATA_HEADS
        add hl,de
        ld de,LD0 + 2
        ld bc,14
        ld a,BANK_DATA0
        jp bank_ldir

demo_fetch:
        ld a,(demo_pend)
        call dir_get
        ld de,FBUF + 2
        ld a,BANK_DATA0
        jp lz_decode
demo_ids: db 'H','M','S','T'

; ------------------------------------------------------------------------------------------------ hardware sprites
; Hardware planes are FIXED per C64 sprite slot (SLOTBASE / SLOTCAP: slots 0 and 2 four planes for the explosion frames, the others two planes, the two status panel
; indicators are the planes 20, 21).  All the patterns that are shown are resident in the sprite pattern table (tools/mkrom.py build_sprites): a frame is just the
; pattern number of a plane in the attribute table, and the line colours of a plane are rewritten only when the colour id of the image on it changes (PCOL).
; Only the explosion frames (dynamic records) upload their pattern and colours into the window of their slot when the frame changes (SKEY).
SPR_PAT         equ 0x7800 - 0x4000     ; VRAM addresses with R#14 = 1
SPR_COL         equ 0x7400 - 0x4000
SPR_ATTR        equ 0x7600 - 0x4000
T_Y2            equ tmp0                ; update_sprites scratch: y / x of the second plane pair, planes left, flags, record, window, ...
T_X2            equ tmp0 + 1
T_N             equ tmp0 + 2
T_FL            equ tmp0 + 3
T_REC           equ tmp0 + 4
T_DYN           equ tmp0 + 6
T_J             equ tmp0 + 7
T_K             equ tmp0 + 8
T_HS            equ tmp0 + 9            ; hardware slot (planes) of the C64 slot being drawn
T_DAT           equ tmp0 + 10
T_SC            equ tmp0 + 12           ; the colour id of the hazard slot being drawn (0 = not looked up yet)
vram_tmp        equ tmp0 + 14
        ASSERT (VIC & 0xFF) == 0
        ASSERT (SATTR & 0xFF) == 0

SLOTBASE:       db 0,4,6,10,12,14,16,18
SLOTCAP:        db 4,2,4,2,2,2,2,2              ; planes of each slot
DYNWIN:         db 0,0xFF,4,0xFF,0xFF,0xFF,0xFF,0xFF   ; pattern number of the explosion window of the slot (0FFh = none)

sprite_init:
        call gc_clear
        ld hl,SPRRAM
        ld de,SPRRAM + 1
        ld bc,0xFF
        ld (hl),0
        ldir
        ld hl,SATTR
        ld b,32
.i:     ld (hl),0xD9            ; y = 217: below the 212 lines (216 would end the sprite list)
        inc hl
        ld (hl),0
        inc hl
        ld (hl),0               ; the patterns of the game planes are set at every frame
        inc hl
        ld (hl),0
        inc hl
        djnz .i
        ld a,62 * 4             ; status panel planes 20, 21: patterns 62, 63
        ld (SATTR + 20 * 4 + 2),a
        ld a,63 * 4
        ld (SATTR + 21 * 4 + 2),a
        xor a
        ld (spr_set),a
        ld (muse_drawn),a
        ld a,1                  ; colour tables: colour 1 (colour id 0 = a hidden plane: with an all transparent table the VDP skips the planes after it)
        ld b,14
        call vdp_reg
        ld hl,SPR_ATTR          ; the whole attribute table once (the planes above SAT_PLANES are never touched again: all hidden)
        call vdp_waddr
        ld hl,SATTR
        ld b,128
        ld c,VDP_D
        otir
        ld hl,SPR_COL
        call vdp_waddr
        ld bc,0x0200
        ld a,1
.cz:    out (VDP_D),a
        dec c
        jr nz,.cz
        djnz .cz
        ld hl,BASEPAT           ; the patterns of the taxi, the walkers and the star
        ld b,BASEPAT_N
        ld c,SPR_N0
        ; falls through

; spr_load_pats: HL = patterns in bank SPR, B = count, C = first pattern number -> sprite pattern table
spr_load_pats:
        push hl
        push bc
        ld a,1
        ld b,14
        call vdp_reg
        pop bc
        ld l,c
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,SPR_PAT
        add hl,de
        call vdp_waddr
        pop hl
.l:     push bc
        ld de,SBUF
        ld bc,32
        ld a,BANK_SPR
        call bank_ldir          ; HL = next pattern
        push hl
        ld hl,SBUF
        ld b,32
        ld c,VDP_D
        otir
        pop hl
        pop bc
        djnz .l
        ret

; sat_ptr: DE = attribute table entry of the first plane of the current slot
sat_ptr:
        ld a,(T_HS)
        ld e,a
        ld d,0
        ld hl,SLOTBASE
        add hl,de
        ld a,(hl)
        add a,a
        add a,a
        ld e,a
        ld d,SATTR >> 8
        ret

; put_xy: A = pos (0, 1 = first pair, 2, 3 = second pair), B / C = y / x of the first pair: y, x -> (DE), DE += 2
put_xy:                         ; (a y of 216 would end the sprite list for the VDP: it is moved one line)
        cp 2
        jr nc,.s
        ld a,b
        cp 216
        jr nz,.y1
        inc a
.y1:    ld (de),a
        inc de
        ld a,c
        ld (de),a
        inc de
        ret
.s:     ld a,(T_Y2)
        cp 216
        jr nz,.y2
        inc a
.y2:    ld (de),a
        inc de
        ld a,(T_X2)
        ld (de),a
        inc de
        ret

; pcol_chk: A = colour id of the image shown on the plane whose attribute entry is at DE: the colour table of the plane is rewritten if it holds another id.
; Preserves HL, DE, BC.
pcol_chk:
        push hl
        push de
        push bc
        ld c,a
        ld a,e
        rrca
        rrca
        and 31                  ; plane
        ld e,a
        ld d,0
        ld hl,PCOL
        add hl,de
        ld a,(hl)
        cp c
        jr z,.same
        ld (hl),c
        ld a,c
        cp 0xC0
        jr nc,.gen
        ld l,c
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld bc,coltab
        add hl,bc
        push hl
        ld l,e
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld bc,SPR_COL
        add hl,bc
        call vdp_waddr
        pop hl
        ld b,16
        ld c,VDP_D
        otir
        jr .same
.gen:   ld d,a                  ; colour id 0C0h + MSX colour: all 16 lines in that colour; 0D0h + colour: the same with the CC bit
        and 15
        bit 4,d
        ld d,a
        jr z,.g0
        or 0x40
        ld d,a
.g0:    ld a,d
        ld l,e
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld bc,SPR_COL
        add hl,bc
        call vdp_waddr
        ld b,16
        ld a,d
.g:     out (VDP_D),a
        djnz .g
.same:  pop bc
        pop de
        pop hl
        ret

; slot_col: -> A = colour id 0C0h + MSX colour of the sprite colour register of the current C64 slot (preserves HL, DE, BC)
slot_col:
        push hl
        push de
        ld a,(spr_slot)
        ld e,a
        ld d,0
        ld hl,VIC + 0x27
        add hl,de
        ld a,(hl)
        and 15
        ld e,a
        ld a,(bg_c64)           ; a background colour ($D021): black and the background colour change places (see bg_check): a black sprite (colour 0 is transparent!)
        or a                    ; takes the entry that holds black now, a sprite in the background colour becomes transparent
        jr z,.ok
        cp e
        jr z,.z
        ld a,e
        or a
        jr nz,.ok
        ld a,(bg_c64)
        ld e,a
        jr .ok
.z:     ld e,0
.ok:    ld hl,c64msx
        add hl,de
        ld a,(hl)
        or 0xC0
        pop de
        pop hl
        ret

; update_sprites: the C64 sprites (VIC shadow) -> attribute table
update_sprites:
        xor a
        ld (muse_want),a
        ld (spr_slot),a
        ld a,20
        ld (PNEXT),a            ; the status panel indicators are the planes 20, 21
        ld a,1
        ld b,14
        call vdp_reg
        ld a,(SCR + 0x3F8)      ; the level change scene: stars in the slots 0..6, the taxi in slot 7: the taxi gets the planes of hardware slot 0, the stars 1..7
        cp 0xDA
        jr nz,.nw
        ld a,(SCR + 0x3FF)
        cp 0xC0
        jr z,.wn
        cp 0xC1
        jr z,.wn
        cp 0xDC
        jr z,.wn
        cp 0xDD
        jr nz,.nw
.wn:    xor a                   ; no collisions in this scene: the results of the frame are zero (coll_valid = the engine reads them as they are)
        ld (coll_ss),a
        ld (coll_sb),a
        inc a
        ld (coll_valid),a
        jr .ws
.nw:    xor a
.ws:    ld hl,warp_on
        cp (hl)
        jr z,.wsame
        ld (hl),a               ; the slots change planes: the explosion windows have to be loaded again
        ld hl,SBLK
        ld de,SBLK + 1
        ld bc,7
        ld (hl),0
        ldir
        ld hl,SKEY
        ld de,SKEY + 1
        ld bc,15
        ld (hl),0
        ldir
.wsame:
        ld hl,SATTR             ; hide the planes in use (the unused planes above SAT_PLANES stay hidden; SATTR is page aligned: INC L)
        ld a,0xD9
        ld b,SAT_PLANES / 4
.pf:    ld (hl),a
        inc l
        inc l
        inc l
        inc l
        ld (hl),a
        inc l
        inc l
        inc l
        inc l
        ld (hl),a
        inc l
        inc l
        inc l
        inc l
        ld (hl),a
        inc l
        inc l
        inc l
        inc l
        djnz .pf
.slot:  ld a,(spr_slot)
        ld e,a
        ld d,0
        ld a,(warp_on)
        or a
        ld a,e
        jr z,.hs
        inc a
        and 7
.hs:    ld (T_HS),a
        ld hl,bit8
        add hl,de
        ld a,(VIC + 0x15)       ; sprite enable bit of this slot?
        and (hl)
        jp z,.off
        ld hl,SCR + 0x3F8       ; sprite pointer
        add hl,de
        ld a,(hl)
        cp 0xDB                 ; MUSE letters ($DB, $DE..$E1): drawn into the background, no sprite
        jp z,.muse
        cp 0xDE
        jr c,.nmu
        cp 0xE2
        jp c,.muse
.nmu:   cp 0x80
        jr c,.norm
        cp 0x90
        jr nc,.norm
        sub 0x80                ; hazard pointer: frame index in the level's set
        ld e,a
        ld d,0
        ld hl,(hzbase)          ; hazmap + (set - 1) * 32 (0 = no set)
        ld a,h
        or l
        jp z,.off
        add hl,de
        add hl,de
        jr .rec
.norm:  ld l,a
        ld h,0
        add hl,hl
        ld de,ptrmap
        add hl,de
.rec:   ld e,(hl)
        inc hl
        ld d,(hl)               ; DE = record
        ld a,d
        or e
        jp z,.off
        ld (T_REC),de
        ld a,(spr_slot)         ; the slot shows something: its planes are not blank any more
        ld e,a
        ld d,0
        ld hl,SBLK
        add hl,de
        ld (hl),d
        ld a,(spr_slot)         ; X (9 bits) -> the 240 dot screen by table
        ld e,a
        ld d,0
        ld hl,bit8
        add hl,de
        ld a,(VIC + 0x10)
        and (hl)
        ld c,a                  ; C <> 0: X bit 8
        ld a,e
        add a,a
        ld l,a
        ld h,VIC >> 8
        ld e,(hl)
        inc l
        ld b,(hl)               ; B = Y
        ld d,XTAB >> 8
        ld a,c
        or a
        jr z,.x0
        inc d
.x0:    ld a,(de)
        cp 0xFF
        jp z,.off               ; off screen
        ld c,a                  ; C = attribute x
        ld a,b
        sub 51                  ; attribute y = C64 screen y - 1 = Y - 50 - 1
        ld b,a
        ld hl,(T_REC)
        ld e,(hl)               ; planes of the record
        inc hl
        ld d,(hl)               ; flags
        inc hl
        ld a,d
        ld (T_FL),a
        ld a,(hl)               ; rows the art was trimmed at the top
        inc hl
        add a,b
        ld b,a                  ; B = y of the first pair
        bit 7,d
        jr nz,.xp
        add a,16                ; the second pair of planes is 16 lines down ...
        ld (T_Y2),a
        ld a,c
        ld (T_X2),a
        jr .cap
.xp:    ld a,b                  ; ... or (flags bit 7) 16 dots to the right
        ld (T_Y2),a
        ld a,c
        add a,16
        ld (T_X2),a
.cap:   ld a,e
        ld (T_N),a
        ld a,(T_HS)         ; at most the planes of the slot
        push hl
        ld e,a
        ld d,0
        ld hl,SLOTCAP
        add hl,de
        ld a,(hl)
        pop hl
        ld e,a
        ld a,(T_N)
        cp e
        jr c,.cl
        ld a,e
.cl:    ld (T_N),a
        ld (T_K),a              ; planes shown (the rest of the slot's planes is blanked)
        ld a,(T_FL)
        bit 6,a
        jr nz,.dyn
        push hl
        call sat_ptr
        pop hl
        ld a,(T_N)
        ld iyl,a                ; planes to write
        xor a
        ld (T_SC),a             ; the colour of the slot is looked up once
.rl:    ld a,(hl)               ; colour id
        inc hl
        cp 0xFD
        jr c,.ci
        ld iyh,a                ; 0FEh = the colour of the slot, 0FDh = the same with the CC bit (the B plane of a multicolor hazard)
        ld a,(T_SC)             ; hazards: the colour of the slot
        or a
        jr nz,.sc
        call slot_col
        ld (T_SC),a
.sc:    ld a,iyh
        cp 0xFD
        ld a,(T_SC)
        jr nz,.ci
        add a,0x10             ; colour id 0D0h + MSX colour: all lines in that colour with CC
.ci:    push hl                ; pcol_chk inline: nothing to do when the plane already has this colour id
        ex af,af'
        ld a,e
        rrca
        rrca
        and 31                  ; plane
        or PCOL & 0xFF          ; PCOL + plane (PCOL ends the page: no carry)
        ld l,a
        ld h,PCOL >> 8
        ex af,af'
        cp (hl)
        jr z,.cs
        call pcol_chk           ; (rare) the colour table of the plane is rewritten
.cs:    pop hl
        ld a,(hl)               ; pos
        inc hl
        cp 2
        jr nc,.p2
        ld a,b                  ; the first pair: y, x (a y of 216 would end the sprite list: moved one line)
        cp 216
        jr nz,.y1
        inc a
.y1:    ld (de),a
        inc de
        ld a,c
        ld (de),a
        inc de
        jr .pn
.p2:    call put_xy
.pn:    ld a,(hl)               ; pattern number * 4
        inc hl
        ld (de),a
        inc de
        inc de
        dec iyl
        jr nz,.rl
        jr .blank
.dyn:   ld a,(T_HS)         ; explosion frame: pattern / colours are uploaded into the window of the slot when the frame changes
        ld e,a
        ld d,0
        push hl
        ld hl,DYNWIN
        add hl,de
        ld a,(hl)
        pop hl
        cp 0xFF
        jp z,.off
        ld (T_DYN),a
        ld e,(hl)               ; data address in bank SPR
        inc hl
        ld d,(hl)
        inc hl
        ld (T_DAT),de
        push hl                 ; HL = pos bytes
        ld a,(spr_slot)
        add a,a
        ld e,a
        ld d,0
        ld hl,SKEY
        add hl,de
        ld de,(T_REC)
        ld a,(hl)
        cp e
        jr nz,.up
        inc hl
        ld a,(hl)
        cp d
        jr nz,.upm
        ld a,(T_HS)         ; the same frame: its colours must still be on the plane
        ld e,a
        ld d,0
        ld hl,SLOTBASE
        add hl,de
        ld e,(hl)
        ld hl,PCOL
        add hl,de
        ld a,(hl)
        cp 0xFF
        jr z,.nup
        jr .up2
.upm:   dec hl
.up:    ld (hl),e
        inc hl
        ld (hl),d
.up2:   push bc
        call dyn_upload
        pop bc
.nup:   call sat_ptr
        pop hl
.dl:    ld a,(hl)               ; pos
        inc hl
        call put_xy
        ld a,(T_DYN)
        add a,a
        add a,a
        ld (de),a
        inc de
        inc de
        ld a,(T_DYN)
        inc a
        ld (T_DYN),a
        ld a,(T_N)
        dec a
        ld (T_N),a
        jr nz,.dl
.blank: ld a,(T_K)
        ld b,a
        call slot_clr
        jp .next
.muse:  ld a,1
        ld (muse_want),a
.off:   ld a,(spr_slot)         ; slot not shown: blank its planes (once), forget its record
        ld e,a
        ld d,0
        ld hl,SBLK
        add hl,de
        ld a,(hl)
        or a
        jp nz,.next             ; blank already
        inc (hl)
        ld b,0
        call slot_clr
        ld a,(spr_slot)
        add a,a
        ld e,a
        ld d,0
        ld hl,SKEY
        add hl,de
        xor a
        ld (hl),a
        inc hl
        ld (hl),a
.next:  ld a,(spr_slot)
        inc a
        ld (spr_slot),a
        cp 8
        jp nz,.slot
        call panel_sprites
        call gate_sprites
        ld a,1                  ; attribute table -> VRAM
        ld b,14
        call vdp_reg
        ld hl,SPR_ATTR
        call vdp_waddr
        ld hl,SATTR
        ld b,SAT_PLANES * 4
        ld c,VDP_D
        otir
        ret

; slot_clr: B = first plane (offset in the slot) that is not shown: the colour tables of the planes of the slot from there on get the colour id 0 (all lines colour 1, the
; plane is off screen).  A stale colour with the CC bit would disturb the planes shown after it, a transparent table makes the VDP skip them (observed: sprites were missing).
slot_clr:
        ld a,(T_HS)
        ld e,a
        ld d,0
        ld hl,SLOTCAP
        add hl,de
        ld c,(hl)
        ld hl,SLOTBASE
        add hl,de
        ld a,(hl)
        add a,b
        ld d,a                  ; D = plane
        ld a,c
        sub b
        ret z
        ret c
        ld b,a
.l:     push bc
        push de
        ld e,d
        ld d,0
        ld hl,PCOL
        add hl,de
        ld a,(hl)
        or a
        jr z,.n
        ld (hl),0
        ld l,e
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld bc,SPR_COL
        add hl,bc
        call vdp_waddr
        ld b,16
        ld a,1
.z:     out (VDP_D),a
        djnz .z
.n:     pop de
        pop bc
        inc d
        djnz .l
        ret

; dyn_upload: pattern (32) and colours (16) of the planes of the dynamic record (data at T_DAT in bank SPR, T_N planes) into the window of the slot
dyn_upload:
        xor a
        ld (T_J),a
        ld hl,(T_DAT)
.u:     ld de,SBUF
        ld bc,48
        ld a,BANK_SPR
        call bank_ldir
        push hl
        ld a,(T_DYN)
        ld hl,T_J
        add a,(hl)
        ld l,a                  ; pattern number of the window
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,SPR_PAT
        add hl,de
        call vdp_waddr
        ld hl,SBUF
        ld b,32
        ld c,VDP_D
        otir
        ld a,(T_HS)
        ld e,a
        ld d,0
        ld hl,SLOTBASE
        add hl,de
        ld a,(T_J)
        add a,(hl)              ; plane
        ld e,a
        ld hl,PCOL
        add hl,de
        ld (hl),0xFF            ; its colours are not a colour id any more
        ld l,e
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,SPR_COL
        add hl,de
        call vdp_waddr
        ld hl,SBUF + 32
        ld b,16
        ld c,VDP_D
        otir
        pop hl
        ld a,(T_J)
        inc a
        ld (T_J),a
        ld e,a
        ld a,(T_N)
        cp e
        jr nz,.u
        ret
bit8:   db 1,2,4,8,16,32,64,128
muse_update:
        ld a,(muse_want)
        or a
        jr z,.nomuse
        ld a,(muse_drawn)
        or a
        ret nz
        inc a
        ld (muse_drawn),a
        jp draw_muse
.nomuse:
        xor a
        ld (muse_drawn),a
        ret

        ALIGN 16
c64msx: db 0,4,3,5,6,7,2,1,8,9,10,11,12,13,14,15   ; C64 colour -> MSX palette entry (tools/mkrom.py C64_TO_MSX)

; logo_palette: palette entry LOGO_PAL <- the colour the title logo has been given (logo_col bit 7 = changed)
logo_palette:
        ld a,(logo_col)
        bit 7,a
        ret z
        and 0x7F
        ld (logo_col),a
        ld hl,c64msx
        add a,l
        ld l,a
        ld a,(hl)               ; MSX palette entry of that C64 colour
        jr pal_copy

; logo_restore: the palette entry LOGO_PAL back to its normal colour (a level starts)
logo_restore:
        ld a,LOGO_PAL
        ; falls through: copy the normal colour of entry A
pal_copy:                       ; A = palette entry whose colour is copied to LOGO_PAL
        add a,a
        ld e,a
        ld d,0
        ld hl,pal_tab
        add hl,de
        ld a,LOGO_PAL
        out (VDP_C),a
        ld a,0x90
        out (VDP_C),a
        ld a,(hl)
        out (VDP_P),a
        inc hl
        ld a,(hl)
        out (VDP_P),a
        ret

; panel_sprites: the two blinking indicators of the status panel as sprites on the planes after the game's sprites (colour = pnl_top / pnl_bot, 0 = off)
panel_sprites:
        ld a,(pnl_ready)
        or a
        call z,pnl_build
        ld d,0                  ; indicator 0 (row 23) and 1 (row 24)
.l:     ld a,(PNEXT)
        add a,d
        cp 32
        ret nc
        ld c,a                  ; C = plane
        ld hl,pnl_top
        ld e,d
        ld a,e
        add a,l
        ld l,a
        ld a,d                  ; the cells must show the indicator glyph (not the title text)
        or a
        ld a,(SCR + 930)
        jr z,.chk
        ld a,(SCR + 970)
.chk:   cp 0x68
        jr nz,.next
        ld a,(hl)               ; C64 colour of the lit state (0 = off)
        or a
        jr z,.next              ; off: the plane stays hidden
        ld hl,c64msx
        add a,l
        ld l,a
        ld b,(hl)               ; B = MSX palette entry
        ld a,c                  ; sprite attribute: y, x (the pattern number is plane * 4 already)
        add a,a
        add a,a
        ld l,a
        ld h,0
        push de
        ld de,SATTR
        add hl,de
        pop de
        ld a,d
        add a,a
        add a,a
        add a,a
        add a,PNL_Y
        ld (hl),a
        inc hl
        ld (hl),PNL_X
        ld a,c                  ; upload the pattern / colours when the plane or the colour changed
        add a,a
        add a,a
        add a,a
        add a,a
        or b
        ld hl,pnl_sig
        ld e,d
        ld a,l
        add a,e
        ld l,a
        ld a,c
        rlca
        rlca
        rlca
        rlca
        and 0xF0
        or b
        cp (hl)
        jr z,.next
        ld (hl),a
        push de
        call pnl_up
        pop de
.next:  inc d
        ld a,d
        cp 2
        jr nz,.l
        ret

; pnl_up: C = plane, B = colour: pattern and line colours of the indicator -> VRAM
pnl_up:
        push bc
        ld a,1
        ld b,14
        call vdp_reg
        pop bc
        ld a,c
        add a,42                ; pattern number 62, 63
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        push bc
        ld de,SPR_PAT
        add hl,de
        call vdp_waddr
        ld hl,PNLBUF
        ld b,32
        ld c,VDP_D
        otir
        pop bc
        push bc
        ld a,1                  ; the pattern 63 ends at 0x8000: the VDP address counter carried into R#14 (= 2): back to 1, else the colours land in page 1 (0xB550)
        ld b,14
        call vdp_reg
        pop bc
        ld l,c
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        push bc
        ld de,SPR_COL
        add hl,de
        call vdp_waddr
        pop bc
        ld c,8
.c:     ld a,b                  ; 8 lines in the colour
        out (VDP_D),a
        dec c
        jr nz,.c
        ld c,8
        xor a
.z:     out (VDP_D),a
        dec c
        jr nz,.z
        ret

; gate_check: the barrier at the top of the screen (row 0, columns 18..21, glyph $67) is shown by two sprites (a 24 dot wide strip, 8 lines): decides gate_on and redraws the 4 cells when it changes
gate_check:
        ld a,(pages_on)
        ld hl,pages_arm
        or (hl)
        jr nz,.off
        ld hl,SCR + 18
        ld a,0x67
        ld b,4
.c:     cp (hl)
        jr nz,.off
        inc hl
        djnz .c
        ld a,(gate_on)
        or a
        ret nz
        inc a
        ld (gate_on),a
        ld (gate_dirty),a
        xor a
        ld (gate_cnt),a         ; no known shapes (the pattern pairs follow as they appear)
        ld (gate_rr),a
        ld (gate_cur),a
        ld a,0xFF
        ld (gate_sig),a
        jr .mark
.off:   ld a,(gate_on)
        or a
        ret z
        xor a
        ld (gate_on),a
        ld a,0xD9               ; the planes go below the screen
        ld (SATTR + GATE_PLANE * 4),a
        ld (SATTR + (GATE_PLANE + 1) * 4),a
.mark:  ld hl,SCR + 18
        ld b,4
.m:     push bc
        push hl
        call dirty_hl
        pop hl
        pop bc
        inc hl
        djnz .m
        ret

; gate_sprites: planes 22, 23 at the barrier (x 116 and 132, the top line); the patterns (glyph $67 four times side by side) and colours are uploaded when the glyph or the colour changed
gate_sprites:
        ld a,(gate_on)
        or a
        ret z
        ld a,(gate_dirty)
        or a
        call nz,gate_shape      ; the glyph changed: its shape's pattern pair (uploaded once per shape)
        ld a,(gate_cur)
        add a,a
        add a,GATE_PAT
        add a,a
        add a,a                 ; pattern number * 4 of the left sprite
        ld c,a
        ld hl,SATTR + GATE_PLANE * 4
        ld (hl),0xFF            ; y = -1: the sprite starts at line 0
        inc hl
        ld (hl),124
        inc hl
        ld (hl),c
        inc hl
        inc hl
        ld (hl),0xFF
        inc hl
        ld (hl),140
        inc hl
        ld a,c
        add a,4
        ld (hl),a
        ld a,(COL + 18)
        and 15
        ld hl,c64msx
        add a,l
        ld l,a
        ld b,(hl)               ; B = MSX palette entry
        ld a,(gate_sig)
        cp b
        ret z
        ld a,b
        ld (gate_sig),a
        push bc
        ld a,1
        ld b,14
        call vdp_reg
        ld hl,SPR_COL + GATE_PLANE * 16
        call vdp_waddr
        pop bc
        ld c,2
.p:     ld d,8
.l:     ld a,b
        out (VDP_D),a
        dec d
        jr nz,.l
        ld d,8
        xor a
.o:     out (VDP_D),a
        dec d
        jr nz,.o
        dec c
        jr nz,.p
        ret

; gate_shape: the glyph $67 was redefined: gate_cur = the pattern pair of its shape.  The barrier cycles through a few shapes (4): each gets a pair of sprite patterns
; (GATE_PAT + 2 * k, + 1) the first time it is seen, later the sprites only switch pattern numbers (no upload, no conversion).
gate_shape:
        xor a
        ld (gate_dirty),a
        ld a,(gate_cnt)
        or a
        jr z,.miss
        ld b,a
        ld de,GSRC
        ld c,0
.f:     ld hl,CH6 + 0x67 * 8
        push de
        push bc
        ld b,8
.c:     ld a,(de)
        cp (hl)
        jr nz,.d
        inc de
        inc hl
        djnz .c
        pop bc
        pop de
        ld a,c
        ld (gate_cur),a
        ret
.d:     pop bc
        pop de
        ld hl,8
        add hl,de
        ex de,hl
        inc c
        djnz .f
.miss:  ld a,(gate_cnt)
        cp 4
        jr c,.add
        ld a,(gate_rr)          ; all 4 pairs are in use: replace one
        ld c,a
        inc a
        cp 4
        jr c,.r
        xor a
.r:     ld (gate_rr),a
        ld a,c
        jr .have
.add:   ld c,a
        inc a
        ld (gate_cnt),a
        ld a,c
.have:  ld (gate_cur),a
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,GSRC
        add hl,de
        ex de,hl
        ld hl,CH6 + 0x67 * 8
        ld bc,8
        ldir                    ; remember the shape
        ld a,1
        ld b,14
        call vdp_reg
        ld a,(gate_cur)
        add a,a
        add a,GATE_PAT
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,SPR_PAT
        add hl,de
        call vdp_waddr
        ld c,0                  ; pattern k: left byte, right byte; pattern k + 1: the last 8 dots, nothing
        call gate_pass
        inc c
        call gate_pass
        inc c
        call gate_pass
        ld b,16
        xor a
.z:     out (VDP_D),a
        djnz .z
        ret

; gate_pass: C = 0: bits 23..16 of the 24 dot strip (the 6 dots of a glyph line g four times), 1: bits 15..8, 2: bits 7..0 -> 8 lines, then 8 empty lines
gate_pass:
        ld hl,CH6 + 0x67 * 8
        ld b,8
.r:     ld a,(hl)
        inc hl
        rrca
        rrca
        and 63
        ld d,a                  ; D = g
        ld a,c
        or a
        jr z,.m0
        dec a
        jr z,.m1
        ld a,d                  ; bits 7..0 = (g & 3) << 6 | g
        and 3
        rrca
        rrca
        or d
        jr .o
.m0:    ld a,d                  ; bits 23..16 = g << 2 | g >> 4
        add a,a
        add a,a
        ld e,a
        ld a,d
        rrca
        rrca
        rrca
        rrca
        and 3
        or e
        jr .o
.m1:    ld a,d                  ; bits 15..8 = (g & 15) << 4 | g >> 2
        and 15
        add a,a
        add a,a
        add a,a
        add a,a
        ld e,a
        ld a,d
        rrca
        rrca
        and 15
        or e
.o:     out (VDP_D),a
        djnz .r
        xor a
        ld b,8
.e:     out (VDP_D),a
        djnz .e
        ret

; pnl_build: PNLBUF <- 8 lines of glyph $68 twice (12 dots), left byte then right byte, lines 8..15 empty
pnl_build:
        ld hl,PNLBUF
        ld de,PNLBUF + 1
        ld bc,31
        ld (hl),0
        ldir
        ld hl,CH6 + 0x68 * 8
        ld ix,PNLBUF
        ld b,8
.r:     ld a,(hl)
        inc hl
        rrca
        rrca
        and 63                  ; g = the 6 dots of one cell line
        ld c,a
        add a,a
        add a,a
        ld d,a                  ; left byte = g << 2 | g >> 4
        ld a,c
        rrca
        rrca
        rrca
        rrca
        and 3
        or d
        ld (ix+0),a
        ld a,c                  ; right byte = (g & 15) << 4
        and 15
        add a,a
        add a,a
        add a,a
        add a,a
        ld (ix+16),a
        inc ix
        djnz .r
        ld a,1
        ld (pnl_ready),a
        ld a,0xFF
        ld (pnl_sig),a
        ld (pnl_sig + 1),a
        ret

; upload: BC = record address (bank SPR), slot = spr_slot: kind byte -> SKIND, patterns and line colours of the used planes -> VRAM, unused planes get colour 0
; draw_muse: the publisher logo bitmap goes straight into the background (SCREEN 5, line 176, x = 88)
draw_muse:
        ld a,1
        ld b,14
        call vdp_reg
        ld hl,0x1830
        ld a,(title_on)         ; the stretched title: the logo sits 12 lines lower
        or a
        jr z,.ns
        ld hl,0x1E30
.ns:    ld (vram_tmp),hl
        ld hl,museimg
        ld b,21
.r:     push bc
        push hl
        ld hl,(vram_tmp)
        call vdp_waddr
        ld bc,128
        add hl,bc
        ld (vram_tmp),hl
        pop hl
        ld b,42
        ld c,VDP_D
        otir
        pop bc
        djnz .r
        ret

        include "sprmap.inc"
museimg:
        include "muse.inc"

; ------------------------------------------------------------------------------------------------ tables (generated by tools/mkrom.py)
        ALIGN 256
PAIRTAB:
        include "pairtab.inc"           ; 64 bytes: [c64 color * 4 + pair] = two dots in the msx colour index
        ALIGN 256
RESAMP:
        include "resamp.inc"
        include "glyphovr.inc"          ; hand drawn 6 dot glyphs (art/glyph6_override.txt): OVR_N entries of code + 8 rows            ; 256 bytes: 8 dots -> 6 dots
pal_tab:
        include "pal.inc"               ; 16 x (R<<4|B, G) in msx colour order
celltab:
        include "celltab.inc"           ; 1000 words: VRAM address of each cell's first byte

        ASSERT $ <= 0xC000
        SAVEBIN "../build/plat2.bin", 0x8000, 0x4000
