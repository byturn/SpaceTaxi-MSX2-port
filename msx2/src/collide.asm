; ------------------------------------------------------------------------------------------------ software collision (resident, page 1)
; C64 $D01E (sprite-sprite) and $D01F (sprite-background) are computed from the ORIGINAL sprite shapes (24x21 bits, multicolor pairs counted as 2 dots) and the
; character RAM (8x8 C64 glyph rows, bit = foreground), in C64 coordinates, so the gameplay (landing, crashes, boarding) matches the original.
; The shape data lives in bank COLL (mkrom.py): TAXI_SPRI blocks at 8000h (pointer $C0.. -> +64 each) and the level sprite files (hazbase).
; The whole computation runs from page 1 with bank COLL switched into page 2 for its duration (page 2 is restored at the end).
hw_rd_collide_ss:               ; the registers and flags of the translated code are preserved (A = result)
        ex af,af'
        push bc
        push de
        push hl
        push ix
        ld a,(coll_valid)
        or a
        call z,collide_calc
        ld a,(coll_ss)
        ld (cv_res),a
        pop ix
        pop hl
        pop de
        pop bc
        ex af,af'
        ld a,(cv_res)
        ret
hw_rd_collide_sb:
        ex af,af'
        push bc
        push de
        push hl
        push ix
        ld a,(coll_valid)
        or a
        call z,collide_calc
        ld a,(coll_sb)
        ld (cv_res),a
        pop ix
        pop hl
        pop de
        pop bc
        ex af,af'
        ld a,(cv_res)
        ret

collide_calc:
        ld a,(bank2)
        ld (cv_bank),a
        ld a,BANK_COLL
        ld (BANK_REG_P2),a
        call cv_gather
        call cv_bg
        call cv_ss
cc_end:
        ld a,(cv_bank)
        ld (BANK_REG_P2),a
        ld a,1
        ld (coll_valid),a
        ret

; ---- cv_gather: fill CVT from the VIC shadow
cv_gather:
        ld ix,CVT
        ld b,0
.s:     ld (ix+0),0
        ld a,(VIC + 0x15)
        ld c,b
        inc c
.sh:    rrca
        dec c
        jr nz,.sh
        jp nc,.next
        ld hl,SCR + 0x3F8       ; sprite pointer -> shape address
        ld e,b
        ld d,0
        add hl,de
        ld a,(hl)
        cp 0xC0
        jr c,.low
        cp 0xED
        jp nc,.next
        sub 0xC0
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,0x8000
        add hl,de
        jr .have
.low:   cp 0x80
        jp c,.next
        cp 0x90
        jp nc,.next
        sub 0x80
        ld c,a
        ld a,(spr_set)
        or a
        jp z,.next
        dec a
        add a,a
        ld e,a
        ld d,0
        ld hl,hazbase
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld l,c
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,de
.have:  ld (ix+5),l
        ld (ix+6),h
        ld a,b                  ; X (9 bits) and Y
        add a,a
        ld e,a
        ld d,0
        ld hl,VIC
        add hl,de
        ld e,(hl)
        inc hl
        ld c,(hl)               ; C = Y
        ld a,(VIC + 0x10)
        ld d,b
        inc d
.mb:    rrca
        dec d
        jr nz,.mb
        ld d,0
        jr nc,.nm
        inc d
.nm:    ld hl,-24
        add hl,de
        ld (ix+1),l
        ld (ix+2),h
        ld l,c
        ld h,0
        ld de,-50
        add hl,de
        ld (ix+3),l
        ld (ix+4),h
        ld a,(VIC + 0x1C)       ; multicolor?
        ld c,b
        inc c
.mc:    rrca
        dec c
        jr nz,.mc
        ld a,0
        rla
        ld (ix+7),a
        ld (ix+0),1
.next:  ld de,8
        add ix,de
        inc b
        ld a,b
        cp 8
        jp nz,.s
        ret

; ---- cv_getrow: IX = sprite entry, A = row (0..20) -> rowA (3 bytes, hires dots; multicolor pairs expanded to 2 dots)
cv_getrow:
        ld hl,rowA
cv_getrow_to:                   ; HL = destination
        push hl
        ld e,a
        add a,a
        add a,e                 ; 3 * row
        ld e,a
        ld d,0
        ld l,(ix+5)
        ld h,(ix+6)
        add hl,de
        pop de                  ; DE = destination
        ld b,3
.b:     ld a,(hl)
        inc hl
        bit 0,(ix+7)
        jr z,.hi
        ld c,a                  ; multicolor: a pair is set when either bit is set
        srl a
        or c
        and 0x55
        ld c,a
        add a,a
        or c
.hi:    ld (de),a
        inc de
        djnz .b
        xor a
        ld (de),a
        ret

; ---- cv_bg: sprite-background collision bits -> coll_sb
cv_bg:
        xor a
        ld (coll_sb),a
        ld hl,CHR + 0x20 * 8    ; is the space glyph really blank? then cells showing it can be skipped without looking at the sprite rows
        ld b,8
        xor a
.bl:    or (hl)
        inc hl
        djnz .bl
        ld (cv_blk),a           ; 0 = space is blank
        ld ix,CVT
        ld a,1
        ld (cv_i),a             ; current slot bit
.s:     ld a,(ix+0)
        or a
        jp z,.next
        ld a,(cv_i)             ; only the sprites whose bit is wanted (cv_sbm)
        ld hl,cv_sbm
        and (hl)
        jp z,.next
        ld a,(cv_blk)           ; whole sprite first: when every cell under its 21 lines is a blank space there is nothing to test
        or a
        jr nz,.full
        ld l,(ix+3)             ; first screen line of the sprite (0 if it starts above the screen)
        ld h,(ix+4)
        ld de,20
        add hl,de               ; last line
        bit 7,h
        jp nz,.next             ; entirely above the screen
        ld a,h
        or a
        ld a,199
        jr nz,.lastok
        ld a,l
        cp 200
        jr c,.lastok
        ld a,199
.lastok: rrca
        rrca
        rrca
        and 0x1F
        ld (cv_r),a             ; last cell row
        ld l,(ix+3)
        ld h,(ix+4)
        bit 7,h
        jr z,.fpos
        xor a                   ; first cell row 0
        jr .fok
.fpos:  ld a,h
        or a
        jp nz,.next             ; below the screen
        ld a,l
        cp 200
        jp nc,.next
        rrca
        rrca
        rrca
        and 0x1F
.fok:   ld (cv_band),a
.pc:    call cv_bandchk         ; A = 1: something under the sprite in this cell row
        or a
        jr nz,.full
        ld a,(cv_band)
        inc a
        ld (cv_band),a
        ld hl,cv_r
        cp (hl)
        jr c,.pc
        jr z,.pc
        jp .next                ; all blank
.full:  xor a
        ld (cv_r),a
        dec a
        ld (cv_band),a
.r:     ld l,(ix+3)             ; screen line of the sprite row
        ld h,(ix+4)
        ld a,(cv_r)
        ld e,a
        ld d,0
        add hl,de
        bit 7,h
        jp nz,.nr
        ld a,h
        or a
        jp nz,.nr
        ld a,l
        cp 200
        jp nc,.nr
        ld (cv_yy),a
        rrca                    ; cell row of this line: skip the whole row when every cell under the sprite is blank
        rrca
        rrca
        and 0x1F
        ld b,a
        ld a,(cv_band)
        cp b
        jr z,.sb
        ld a,b
        ld (cv_band),a
        call cv_bandchk
        ld (cv_bnb),a
.sb:    ld a,(cv_bnb)
        or a
        jp z,.nr
        ld a,(cv_r)
        call cv_getrow
        ld hl,rowA              ; empty row?
        ld a,(hl)
        inc hl
        or (hl)
        inc hl
        or (hl)
        jp z,.nr
        ld a,(ix+1)             ; shift the 32-bit window right by x0 & 7
        and 7
        jr z,.ns
        ld b,a
.sr:    ld hl,rowA
        srl (hl)
        inc hl
        rr (hl)
        inc hl
        rr (hl)
        inc hl
        rr (hl)
        djnz .sr
.ns:    ld a,(cv_yy)            ; cell row offset = (line / 8) * 40
        rrca
        rrca
        rrca
        and 0x1F
        ld l,a
        ld h,0
        ld d,h
        ld e,l
        add hl,hl
        add hl,hl
        add hl,de               ; * 5
        add hl,hl
        add hl,hl
        add hl,hl               ; * 40
        ld (cv_cell),hl
        ld l,(ix+1)             ; first cell column = x0 >> 3 (arithmetic)
        ld h,(ix+2)
        sra h
        rr l
        sra h
        rr l
        sra h
        rr l
        ld a,4
        ld (cv_k),a
        ld iy,rowA
.k:     bit 7,h                 ; column < 0
        jr nz,.kn
        ld a,h
        or a
        jr nz,.kn
        ld a,l
        cp 40
        jr nc,.kn
        push hl
        ld de,(cv_cell)
        add hl,de
        ld de,SCR
        add hl,de
        ld l,(hl)               ; character
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,CHR
        add hl,de
        ld a,(cv_yy)
        and 7
        ld e,a
        ld d,0
        add hl,de
        ld a,(hl)               ; glyph row
        and (iy+0)
        pop hl
        jr nz,.hit
.kn:    inc hl
        inc iy
        ld a,(cv_k)
        dec a
        ld (cv_k),a
        jr nz,.k
.nr:    ld a,(cv_r)
        inc a
        ld (cv_r),a
        cp 21
        jp nz,.r
        jr .next
.hit:   ld a,(cv_i)
        ld hl,coll_sb
        or (hl)
        ld (hl),a
.next:  ld de,8
        add ix,de
        ld a,(cv_i)
        add a,a
        ld (cv_i),a
        jp nz,.s
        ret

; cv_bandchk: IX = sprite, cv_band = cell row -> A = 1 when one of the 4 cells under the sprite may collide, 0 when all are blank spaces
cv_bandchk:
        ld a,(cv_blk)
        or a
        jr nz,.yes
        ld a,(cv_band)
        ld l,a
        ld h,0
        ld d,h
        ld e,l
        add hl,hl
        add hl,hl
        add hl,de
        add hl,hl
        add hl,hl
        add hl,hl               ; * 40
        ld de,SCR
        add hl,de
        ex de,hl                ; DE = first cell of the row
        ld l,(ix+1)
        ld h,(ix+2)
        sra h
        rr l
        sra h
        rr l
        sra h
        rr l                    ; HL = first cell column (signed)
        ld b,4
.c:     bit 7,h
        jr nz,.nx
        ld a,h
        or a
        jr nz,.nx
        ld a,l
        cp 40
        jr nc,.nx
        push hl
        add hl,de
        ld a,(hl)
        pop hl
        cp 0x20
        jr nz,.yes
.nx:    inc hl
        djnz .c
        xor a
        ret
.yes:   ld a,1
        ret

; ---- cv_ss: sprite-sprite collision bits -> coll_ss
cv_ss:
        xor a
        ld (coll_ss),a
        xor a
        ld (cv_i),a             ; slot i
.i:     ld a,(cv_i)
        add a,a
        add a,a
        add a,a
        ld e,a
        ld d,0
        ld ix,CVT
        add ix,de
        ld a,(ix+0)
        or a
        jp z,.ni
        ld a,(cv_i)
        inc a
        ld (cv_j),a
.j:     ld a,(cv_j)
        cp 8
        jp nc,.ni
        add a,a
        add a,a
        add a,a
        ld e,a
        ld d,0
        ld iy,CVT
        add iy,de
        ld a,(iy+0)
        or a
        jp z,.nj
        ; dx = x0j - x0i, dy = yj - yi (16 bit)
        ld l,(iy+1)
        ld h,(iy+2)
        ld e,(ix+1)
        ld d,(ix+2)
        or a
        sbc hl,de
        ld (cv_dx),hl
        ld l,(iy+3)
        ld h,(iy+4)
        ld e,(ix+3)
        ld d,(ix+4)
        or a
        sbc hl,de
        ld (cv_dy),hl
        ; bounding boxes: -24 < dx < 24, -21 < dy < 21
        ld hl,(cv_dx)
        ld a,h
        or a
        jr z,.dxp
        inc a
        jp nz,.nj
        ld a,l
        cp 0xE9
        jp c,.nj
        jr .dxok
.dxp:   ld a,l
        cp 24
        jp nc,.nj
.dxok:  ld hl,(cv_dy)
        ld a,h
        or a
        jr z,.dyp
        inc a
        jp nz,.nj
        ld a,l
        cp 0xEC
        jp c,.nj
        jr .dyok
.dyp:   ld a,l
        cp 21
        jp nc,.nj
.dyok:  xor a
        ld (cv_r),a             ; row of sprite i
.row:   ld hl,(cv_dy)           ; row of sprite j = r - dy
        ld a,(cv_r)
        ld e,a
        ld d,0
        ex de,hl
        or a
        sbc hl,de               ; HL = r - dy
        bit 7,h
        jp nz,.nrow
        ld a,h
        or a
        jp nz,.nrow
        ld a,l
        cp 21
        jp nc,.nrow
        push af                 ; row of j
        ld a,(cv_r)
        call cv_getrow          ; rowA <- sprite i (IX)
        pop af
        push ix
        push iy
        pop ix                  ; IX = sprite j
        ld hl,rowB
        call cv_getrow_to
        pop ix
        ld hl,(cv_dx)           ; align: dx >= 0 -> shift row j right by dx, else row i right by -dx
        bit 7,h
        jr z,.pos
        ld a,l
        neg
        ld b,a
        ld hl,rowA
        jr .shift
.pos:   ld b,l
        ld hl,rowB
.shift: ld a,b
        or a
        jr z,.cmp
        ld d,h
        ld e,l
.sl:    ld h,d
        ld l,e
        srl (hl)
        inc hl
        rr (hl)
        inc hl
        rr (hl)
        djnz .sl
.cmp:   ld a,(rowA)
        ld hl,rowB
        and (hl)
        jr nz,.hit
        ld a,(rowA + 1)
        ld hl,rowB + 1
        and (hl)
        jr nz,.hit
        ld a,(rowA + 2)
        ld hl,rowB + 2
        and (hl)
        jr nz,.hit
.nrow:  ld a,(cv_r)
        inc a
        ld (cv_r),a
        cp 21
        jp nz,.row
.nj:    ld a,(cv_j)
        inc a
        ld (cv_j),a
        jp .j
.hit:   ld a,(cv_i)             ; set bits i and j
        ld b,a
        ld a,1
        inc b
.bi:    dec b
        jr z,.bie
        add a,a
        jr .bi
.bie:   ld c,a
        ld a,(cv_j)
        ld b,a
        ld a,1
        inc b
.bj:    dec b
        jr z,.bje
        add a,a
        jr .bj
.bje:   or c
        ld hl,coll_ss
        or (hl)
        ld (hl),a
        jr .nj
.ni:    ld a,(cv_i)
        inc a
        ld (cv_i),a
        cp 7
        jp nz,.i
        ret
