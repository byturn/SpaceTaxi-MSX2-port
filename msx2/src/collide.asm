; ------------------------------------------------------------------------------------------------ software collision (resident, page 1)
; C64 $D01E (sprite-sprite) and $D01F (sprite-background) are computed from the shapes of the sprites as they are SHOWN (the 16 x 16 hardware sprite patterns) and the
; 6 x 8 glyphs of the cells (CH6), in dots of the 240 dot screen.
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

; ---- the shapes are the 16 dot wide row masks of the hardware sprite patterns (tools/mkrom.py build_sprites, bank COLL): [rows][yoff][2 bytes per row, MSB = left dot]
; positions are in dots of the 240 dot screen: x relative to the cell grid, y = screen line (the sprite's top line = Y - 50 + yoff); a background cell is 6 x 8 dots (CH6)
cv_col0         equ tmp0                ; first cell column under the sprite (signed byte)
cv_yoff         equ tmp0 + 1
cv_pi           equ tmp0 + 2            ; cv_ss: row pointers of the two shapes, their row counts
cv_pj           equ tmp0 + 4
cv_ni           equ tmp0 + 6
cv_nj           equ tmp0 + 7
cv_line         equ cv_dx               ; word: screen line of the shape row being tested
cv_rowp         equ cv_dy               ; word: its row mask
cv_cellp        equ cv_cell             ; word: address of the first cell of the band in SCR
cv_gr           equ cv_yy               ; glyph row of the line
cv_nrows        equ cv_r
cv_flags        equ cv_k                ; cells of the band (bit k = column col0 + k) that can be hit
cv_off          equ cv_j                ; dot offset inside the first cell

; ---- cv_gather: fill CVT from the VIC shadow ([0] active, [1,2] x dots, [3,4] top line, [5,6] shape)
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
        ld hl,SCR + 0x3F8       ; sprite pointer -> shape
        ld e,b
        ld d,0
        add hl,de
        ld a,(hl)
        cp 0x80
        jr c,.nrm
        cp 0x90
        jr nc,.nrm
        sub 0x80                ; hazard pointer: frame index in the level's set
        ld c,a
        ld a,(spr_set)
        or a
        jp z,.next
        dec a
        add a,a
        add a,a
        add a,a
        add a,a
        add a,c
        ld l,a
        ld h,0
        add hl,hl
        ld de,hazcol
        add hl,de
        jr .have
.nrm:   ld l,a
        ld h,0
        add hl,hl
        ld de,ptrcol
        add hl,de
.have:  ld e,(hl)
        inc hl
        ld d,(hl)
        ld a,d
        or e
        jp z,.next
        ld (ix+5),e
        ld (ix+6),d
        inc de
        ld a,(de)
        ld (cv_yoff),a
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
        add hl,de               ; HL = X - 24
        ld d,h
        ld e,l
        sra d
        rr e
        sra d
        rr e
        or a
        sbc hl,de               ; * 3/4: the x of the 240 dot screen
        bit 7,h
        jr nz,.xo
        ld a,h
        or a
        jp nz,.next
        ld a,l
        cp 240
        jp nc,.next             ; off screen
.xo:    ld (ix+1),l
        ld (ix+2),h
        ld l,c
        ld h,0
        ld de,-50
        add hl,de
        ld a,(cv_yoff)
        ld e,a
        ld d,0
        add hl,de
        ld (ix+3),l
        ld (ix+4),h
        ld (ix+0),1
.next:  ld de,8
        add ix,de
        inc b
        ld a,b
        cp 8
        jp nz,.s
        ret

; ---- cv_bg: sprite-background collision bits -> coll_sb
cv_bg:
        xor a
        ld (coll_sb),a
        ld hl,CH6 + 0x20 * 8    ; is the space glyph really blank? then the cells showing it are skipped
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
        jr z,.next
        ld a,(cv_i)             ; only the sprites whose bit is wanted (cv_sbm)
        ld hl,cv_sbm
        and (hl)
        jr z,.next
        call cv_one
        jr z,.next
        ld a,(cv_i)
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

; cv_one: IX = sprite -> NZ when one of its dots touches a dot of a background glyph
cv_one:
        ld l,(ix+5)
        ld h,(ix+6)
        ld a,(hl)
        ld (cv_nrows),a
        inc hl
        inc hl
        ld (cv_rowp),hl
        ld l,(ix+3)
        ld h,(ix+4)
        ld (cv_line),hl
        ld l,(ix+1)             ; x (-18..239): first cell column and dot offset from the tables
        ld h,(ix+2)
        ld de,18 + DIV6Q
        add hl,de
        ld a,(hl)
        sub 3
        ld (cv_col0),a
        ld de,DIV6R - DIV6Q
        add hl,de
        ld a,(hl)
        ld (cv_off),a
        ld a,0xFF
        ld (cv_band),a
.r:     ld hl,(cv_line)
        bit 7,h
        jp nz,.nr
        ld a,h
        or a
        jp nz,.no
        ld a,l
        cp 200
        jp nc,.no
        and 7
        ld (cv_gr),a
        ld a,l
        rrca
        rrca
        rrca
        and 0x1F
        ld b,a                  ; cell row
        ld a,(cv_band)
        cp b
        jr z,.sb
        ld a,b
        ld (cv_band),a
        call cv_bandflags
.sb:    ld a,(cv_flags)
        or a
        jp z,.nr
        ld hl,(cv_rowp)         ; row mask -> 24 dot window (W2 W1 W0) shifted by the offset in the cell
        ld b,(hl)
        inc hl
        ld c,(hl)
        ld d,0
        ld a,(cv_off)
        or a
        jr z,.ns
        ld e,a
.sr:    srl b
        rr c
        rr d
        dec e
        jr nz,.sr
.ns:    ld a,b                  ; the 6 dots of the cells (bits 7-2)
        and 0xFC
        ld (rowA),a
        ld a,b
        rrca
        rrca
        and 0xC0
        ld e,a
        ld a,c
        srl a
        srl a
        and 0x3C
        or e
        ld (rowA + 1),a
        ld a,c
        rlca
        rlca
        rlca
        rlca
        and 0xF0
        ld e,a
        ld a,d
        rrca
        rrca
        rrca
        rrca
        and 0x0C
        or e
        ld (rowA + 2),a
        ld a,d
        add a,a
        add a,a
        ld (rowA + 3),a
        ld a,(cv_flags)
        ld e,a
        ld hl,(cv_cellp)
        ld iy,rowA
        ld d,4
.k:     srl e
        jr nc,.kn
        ld a,(hl)               ; the glyph row of the cell
        push hl
        push de
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,CH6
        add hl,de
        ld a,(cv_gr)
        ld e,a
        ld d,0
        add hl,de
        ld a,(hl)
        and (iy+0)
        pop de
        pop hl
        jr nz,.hit
.kn:    inc hl
        inc iy
        dec d
        jr nz,.k
.nr:    ld hl,(cv_rowp)
        inc hl
        inc hl
        ld (cv_rowp),hl
        ld hl,(cv_line)
        inc hl
        ld (cv_line),hl
        ld hl,cv_nrows
        dec (hl)
        jp nz,.r
.no:    xor a
        ret
.hit:   ld a,1
        or a
        ret

; cv_bandflags: B = cell row -> cv_cellp = address of the cell under the left end of the sprite, cv_flags = the 4 cells that can be hit (inside the screen, not blank)
cv_bandflags:
        ld l,b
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
        ld a,(cv_col0)
        ld e,a
        ld d,0
        bit 7,e
        jr z,.p
        dec d
.p:     add hl,de
        ld (cv_cellp),hl
        ld a,(cv_col0)
        ld c,a
        ld b,4
        ld d,0
        ld e,1
.c:     ld a,c
        cp 40
        jr nc,.nx               ; column outside the screen (negative columns are >= 128)
        ld a,(cv_blk)
        or a
        jr nz,.yes
        ld a,(hl)
        cp 0x20
        jr z,.nx
.yes:   ld a,d
        or e
        ld d,a
.nx:    inc hl
        inc c
        sla e
        djnz .c
        ld a,d
        ld (cv_flags),a
        ret

; ---- cv_ss: sprite-sprite collision bits -> coll_ss.  Only the pairs with the taxi (slot 0) are tested: the engine reads bit 0 (the taxi touched something) and the bits of the
; sprites it touched; pairs of two other sprites are not computed
cv_ss:
        xor a
        ld (coll_ss),a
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
        ld l,(iy+1)             ; dx = xj - xi: |dx| < 16
        ld h,(iy+2)
        ld e,(ix+1)
        ld d,(ix+2)
        or a
        sbc hl,de
        ld a,h
        or a
        jr z,.dp
        inc a
        jp nz,.nj
        ld a,l
        cp 0xF1
        jp c,.nj
        jr .dxk
.dp:    ld a,l
        cp 16
        jp nc,.nj
.dxk:   ld (cv_dx),a
        ld l,(iy+3)             ; dy = yj - yi: -32 .. 31
        ld h,(iy+4)
        ld e,(ix+3)
        ld d,(ix+4)
        or a
        sbc hl,de
        ld a,h
        or a
        jr z,.yp
        inc a
        jp nz,.nj
        ld a,l
        cp 0xE0
        jp c,.nj
        jr .yk
.yp:    ld a,l
        cp 32
        jp nc,.nj
.yk:    ld (cv_dy),a
        ld l,(ix+5)             ; the shapes
        ld h,(ix+6)
        ld a,(hl)
        ld (cv_ni),a
        inc hl
        inc hl
        ld (cv_pi),hl
        ld l,(iy+5)
        ld h,(iy+6)
        ld a,(hl)
        ld (cv_nj),a
        inc hl
        inc hl
        ld (cv_pj),hl
        ld a,(cv_dy)            ; the rows of both shapes that are on the same lines: count in B
        bit 7,a
        jr nz,.neg
        ld c,a
        ld a,(cv_ni)
        sub c
        jp z,.nj
        jp c,.nj
        ld b,a
        ld a,(cv_nj)
        cp b
        jr nc,.c1
        ld b,a
.c1:    ld a,c                  ; shape i starts at its row dy
        add a,a
        ld e,a
        ld d,0
        ld hl,(cv_pi)
        add hl,de
        ld (cv_pi),hl
        jr .go
.neg:   neg
        ld c,a                  ; shape j starts at its row -dy
        ld a,(cv_nj)
        sub c
        jp z,.nj
        jp c,.nj
        ld b,a
        ld a,(cv_ni)
        cp b
        jr nc,.c2
        ld b,a
.c2:    ld a,c
        add a,a
        ld e,a
        ld d,0
        ld hl,(cv_pj)
        add hl,de
        ld (cv_pj),hl
.go:    ld hl,(cv_pi)
        ld d,(hl)
        inc hl
        ld e,(hl)
        inc hl
        ld (cv_pi),hl           ; DE = row of i
        ld hl,(cv_pj)
        ld a,(hl)
        inc hl
        ld c,(hl)
        inc hl
        ld (cv_pj),hl
        ld h,a
        ld l,c                  ; HL = row of j
        ld a,(cv_dx)            ; align: dx >= 0 -> shift row j right by dx, else row i right by -dx
        bit 7,a
        jr nz,.sa
        or a
        jr z,.cmp
        push bc
        ld b,a
.sj:    srl h
        rr l
        djnz .sj
        pop bc
        jr .cmp
.sa:    neg
        push bc
        ld b,a
.si:    srl d
        rr e
        djnz .si
        pop bc
.cmp:   ld a,h
        and d
        jr nz,.hit
        ld a,l
        and e
        jr nz,.hit
        djnz .go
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
.ni:    ret                     ; only the taxi (slot 0) against the others: O(n)
